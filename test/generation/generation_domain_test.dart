import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/features/generation/domain/generation_job.dart';

void main() {
  group('GenerationJob', () {
    test('parses snake_case rows with a nested project title', () {
      final job = GenerationJob.fromMap({
        'id': 'job-1',
        'firebase_uid': 'uid-1',
        'project_id': 'project-1',
        'job_type': 'generate',
        'status': 'generating',
        'provider': 'siliconflow',
        'text_model': 'openrouter/text',
        'image_model': 'Qwen/Qwen-Image',
        'requested_count': 3,
        'completed_count': 1,
        'failed_count': 1,
        'error_code': '',
        'error_message': '',
        'cancel_requested': false,
        'created_at': '2026-12-10T09:00:00Z',
        'updated_at': '2026-12-10T09:01:00Z',
        'project': {'video_title': 'Real project title'},
      });

      expect(job.id, 'job-1');
      expect(job.ownerUid, 'uid-1');
      expect(job.type, GenerationJobType.generate);
      expect(job.status, GenerationJobStatus.generating);
      expect(job.isActive, isTrue);
      expect(job.textModel, 'openrouter/text');
      expect(job.errorCode, isNull);
      expect(job.displayTitle, 'Real project title');
      expect(job.countsLabel, '1 of 3');
      expect(job.pendingCount, 1);
      expect(job.createdAt.year, 2026);
    });

    test('clamps untrusted counts and falls back to safe defaults', () {
      final job = GenerationJob.fromMap({
        'requested_count': 99,
        'completed_count': -4,
        'failed_count': '2',
        'status': 'not-a-status',
        'job_type': 'not-a-type',
      });

      expect(job.requestedCount, 5);
      expect(job.completedCount, 0);
      expect(job.failedCount, 2);
      expect(job.status, GenerationJobStatus.queued);
      expect(job.type, GenerationJobType.generate);
      expect(job.displayTitle, 'Untitled thumbnail');
      expect(job.isActive, isTrue);
      expect(job.projectTitle, isEmpty);
    });

    test('copyWith updates counts and can clear error fields', () {
      final job = GenerationJob.fromMap({
        'id': 'job-1',
        'status': 'failed',
        'requested_count': 2,
        'completed_count': 1,
        'failed_count': 1,
        'error_code': 'provider_error',
        'error_message': 'Provider rejected the request.',
      });

      final retried = job.copyWith(
        status: GenerationJobStatus.preparing,
        errorCode: '',
        errorMessage: '',
        cancelRequested: false,
      );

      expect(retried.id, job.id);
      expect(retried.status, GenerationJobStatus.preparing);
      expect(retried.errorCode, isEmpty);
      expect(retried.errorMessage, isEmpty);
      expect(retried.completedCount, 1);
      expect(retried.canRetry, isFalse);
      expect(job.canRetry, isTrue);
    });

    test('status helpers match the durable lifecycle', () {
      expect(GenerationJobStatus.values.where((status) => status.isActive), [
        GenerationJobStatus.queued,
        GenerationJobStatus.preparing,
        GenerationJobStatus.generating,
        GenerationJobStatus.saving,
      ]);
      expect(GenerationJobStatus.completed.isTerminal, isTrue);
      expect(GenerationJobStatus.partiallyCompleted.isTerminal, isTrue);
      expect(GenerationJobStatus.failed.isTerminal, isTrue);
      expect(GenerationJobStatus.cancelled.isTerminal, isTrue);
      expect(
        GenerationJobStatus.fromStorage('partially_completed'),
        GenerationJobStatus.partiallyCompleted,
      );
    });
  });

  group('GenerationJobView', () {
    test('splits completed and failed variations without hiding failures', () {
      final view = GenerationJobView(
        job: GenerationJob.fromMap({
          'id': 'job-1',
          'status': 'partially_completed',
          'requested_count': 2,
          'completed_count': 1,
          'failed_count': 1,
        }),
        outputs: [
          GenerationOutput.fromMap({
            'id': 'job-1-v1',
            'job_id': 'job-1',
            'variation_index': 1,
            'status': 'completed',
            'image_id': 'image-1',
          }),
          GenerationOutput.fromMap({
            'id': 'job-1-v2',
            'job_id': 'job-1',
            'variation_index': 2,
            'status': 'failed',
            'error_code': 'provider_error',
            'error_message': 'The provider timed out.',
          }),
        ],
      );

      expect(view.hasCompletedOutputs, isTrue);
      expect(view.completedOutputs.single.imageId, 'image-1');
      expect(view.failedOutputs.single.errorMessage, 'The provider timed out.');
      expect(view.failedOutputs.single.canRetry, isTrue);
      expect(view.job.status, GenerationJobStatus.partiallyCompleted);
      expect(view.job.canRetry, isTrue);
    });

    test('fromResponse tolerates empty or malformed responses', () {
      final empty = GenerationJobView.fromResponse(const {});
      expect(empty.outputs, isEmpty);
      expect(empty.job.status, GenerationJobStatus.queued);
      expect(empty.projectTitle, isEmpty);

      final parsed = GenerationJobView.fromResponse({
        'job': {'id': 'job-2', 'status': 'completed'},
        'outputs': [
          {'id': 'job-2-v1', 'status': 'completed'},
          'not-a-map',
        ],
        'projectTitle': 'Title',
      });
      expect(parsed.job.id, 'job-2');
      expect(parsed.outputs, hasLength(1));
      expect(parsed.projectTitle, 'Title');
      expect(parsed.withProjectTitle('').projectTitle, 'Title');
      expect(parsed.withProjectTitle('New').projectTitle, 'New');
    });
  });

  group('GenerationOutput', () {
    test('only failed and cancelled variations are retryable', () {
      for (final status in GenerationOutputStatus.values) {
        final output = GenerationOutput.fromMap({
          'variation_index': 1,
          'status': status.storageValue,
        });
        expect(
          output.canRetry,
          status == GenerationOutputStatus.failed ||
              status == GenerationOutputStatus.cancelled,
          reason: status.storageValue,
        );
      }
      final output = GenerationOutput.fromMap({
        'variation_index': 3,
        'status': 'completed',
      });
      expect(output.label, 'Variation 3');
      expect(output.imageId, isNull);
      expect(output.editInstruction, isEmpty);
    });

    test('clamps a malformed variation index', () {
      final output = GenerationOutput.fromMap({'variation_index': 42});
      expect(output.variationIndex, 5);
    });
  });

  group('ImageEdit', () {
    test('reports completion, keep state and mask usage honestly', () {
      final edit = ImageEdit.fromMap({
        'id': 'job-1-edit',
        'firebase_uid': 'uid-1',
        'project_id': 'project-1',
        'parent_image_id': 'image-1',
        'result_image_id': 'image-2',
        'instruction': 'Replace the background.',
        'mode': 'region',
        'mask_path': 'uid/projects/p1/masks/job-1-edit.png',
        'status': 'completed',
        'kept_at': '2026-12-10T09:10:00Z',
        'created_at': '2026-12-10T09:00:00Z',
      });

      expect(edit.isCompleted, isTrue);
      expect(edit.isKept, isTrue);
      expect(edit.usedMask, isTrue);
      expect(edit.resultImageId, 'image-2');
    });

    test('a region edit without a mask is not claimed as masked', () {
      final edit = ImageEdit.fromMap({
        'id': 'edit-2',
        'parent_image_id': 'image-1',
        'mode': 'region',
        'status': 'failed',
      });
      expect(edit.usedMask, isFalse);
      expect(edit.isCompleted, isFalse);
      expect(edit.isKept, isFalse);
    });
  });
}
