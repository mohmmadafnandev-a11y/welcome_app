import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/config/app_environment.dart';
import 'package:stillcraft/features/generation/application/generation_providers.dart';
import 'package:stillcraft/features/generation/data/generation_failures.dart';
import 'package:stillcraft/features/generation/domain/generation_job.dart';
import 'package:stillcraft/features/projects/application/project_providers.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';

import '../support/fakes.dart';

ProviderContainer generationContainer(
  FakeGenerationRepository repository, {
  required List<String> ids,
}) {
  final container = ProviderContainer(
    overrides: [
      appEnvironmentProvider.overrideWithValue(testEnvironment()),
      generationRepositoryProvider.overrideWithValue(repository),
      idGeneratorProvider.overrideWithValue(() {
        if (ids.isEmpty) return 'fallback-id';
        return ids.removeAt(0);
      }),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('generate passes a client-generated job and request id', () async {
    final repository = FakeGenerationRepository();
    final container = generationContainer(repository, ids: ['job-9', 'req-9']);
    final actions = container.read(generationActionsProvider);

    final view = await actions.generate(
      testProject(id: 'project-1', imageQuantity: 4),
    );

    expect(view.job.id, 'job-9');
    expect(repository.startCalls, 1);
    expect(repository.jobs['job-9']!.projectId, 'project-1');
  });

  test(
    'generate refuses an archived project without calling the provider',
    () async {
      final repository = FakeGenerationRepository();
      final container = generationContainer(
        repository,
        ids: ['job-9', 'req-9'],
      );
      final actions = container.read(generationActionsProvider);

      await expectLater(
        actions.generate(testProject(archivedAt: DateTime(2026, 12, 1))),
        throwsA(
          isA<GenerationFailure>()
              .having(
                (error) => error.code,
                'code',
                GenerationFailureCode.validation,
              )
              .having(
                (error) => error.message,
                'message',
                contains('Restore this project'),
              ),
        ),
      );
      expect(repository.startCalls, 0);
    },
  );

  test(
    'edit uploads a real mask and replacement then starts a whole-image edit',
    () async {
      final repository = FakeGenerationRepository();
      final container = generationContainer(repository, ids: []);
      final actions = container.read(generationActionsProvider);

      final view = await actions.edit(
        image: testProjectImage(id: 'image-1', projectId: 'project-1'),
        instruction: '  Replace the sky with a storm.  ',
        editId: 'job-1-edit',
        jobId: 'job-1',
        clientRequestId: 'req-1',
        maskPng: const [1, 2, 3, 4],
        replacementBytes: const [9, 8, 7],
        replacementMime: 'image/jpeg',
      );

      expect(repository.editCalls, 1);
      expect(repository.uploadCalls, 2);
      expect(
        repository.uploadedAssetPaths.where((path) => path.contains('/masks/')),
        hasLength(1),
      );
      expect(
        repository.uploadedAssetPaths.where(
          (path) => path.contains('/replacements/'),
        ),
        hasLength(1),
      );
      expect(repository.uploadedAssetPaths.last, endsWith('.jpg'));

      final output = view.outputs.single;
      expect(output.editInstruction, 'Replace the sky with a storm.');
      expect(output.parentImageId, 'image-1');
      expect(output.maskPath, contains('/masks/'));
      expect(output.replacementPath, contains('/replacements/'));
      expect(view.job.type, GenerationJobType.edit);
    },
  );

  test('edit validates instruction length before uploading anything', () async {
    final repository = FakeGenerationRepository();
    final container = generationContainer(repository, ids: []);
    final actions = container.read(generationActionsProvider);

    await expectLater(
      actions.edit(
        image: testProjectImage(),
        instruction: '  fix ',
        editId: 'job-1-edit',
        jobId: 'job-1',
        clientRequestId: 'req-1',
      ),
      throwsA(isA<GenerationFailure>()),
    );
    expect(repository.uploadCalls, 0);
    expect(repository.editCalls, 0);
  });

  test(
    'edit rejects an unsupported replacement format before upload',
    () async {
      final repository = FakeGenerationRepository();
      final container = generationContainer(repository, ids: []);
      final actions = container.read(generationActionsProvider);

      await expectLater(
        actions.edit(
          image: testProjectImage(),
          instruction: 'Replace the foreground.',
          editId: 'job-1-edit',
          jobId: 'job-1',
          clientRequestId: 'req-1',
          replacementBytes: const [1, 2, 3],
          replacementMime: 'image/gif',
        ),
        throwsA(
          isA<GenerationFailure>().having(
            (error) => error.message,
            'message',
            contains('PNG, JPEG or WebP'),
          ),
        ),
      );
      expect(repository.uploadCalls, 0);
      expect(repository.editCalls, 0);
    },
  );

  test('retry, cancel and keep hit the repository once each', () async {
    final repository = FakeGenerationRepository();
    final container = generationContainer(repository, ids: []);
    final actions = container.read(generationActionsProvider);
    final job = testGenerationJob(id: 'job-1');
    repository.seedJob(
      job.copyWith(
        status: GenerationJobStatus.partiallyCompleted,
        completedCount: 1,
        failedCount: 1,
      ),
      outputs: [
        testGenerationOutput(id: 'job-1-v1'),
        testGenerationOutput(
          id: 'job-1-v2',
          variationIndex: 2,
          status: GenerationOutputStatus.failed,
          imageId: null,
        ),
      ],
    );

    await actions.retryOutput(job, repository.outputs['job-1']!.last);
    await actions.cancelJob(job);
    await actions.keepEdit(editId: 'job-1-edit', projectId: 'project-1');

    expect(repository.retryCalls, 1);
    expect(repository.retriedOutputIds, ['job-1-v2']);
    expect(repository.cancelCalls, 1);
    expect(repository.keepCalls, 1);
    expect(repository.keptEditIds, ['job-1-edit']);
  });

  test('recovery only resumes stale active jobs and does it once', () async {
    final repository = FakeGenerationRepository();
    final now = DateTime.now();
    repository.seedJob(
      testGenerationJob(
        id: 'stale',
        status: GenerationJobStatus.generating,
        requestedCount: 2,
        completedCount: 0,
        createdAt: now.subtract(const Duration(minutes: 5)),
        updatedAt: now.subtract(const Duration(minutes: 2)),
      ),
    );
    repository.seedJob(
      testGenerationJob(
        id: 'fresh',
        status: GenerationJobStatus.queued,
        createdAt: now,
        updatedAt: now,
      ),
    );
    repository.seedJob(
      testGenerationJob(
        id: 'done',
        status: GenerationJobStatus.failed,
        createdAt: now.subtract(const Duration(minutes: 9)),
        updatedAt: now.subtract(const Duration(minutes: 9)),
      ),
    );
    final container = generationContainer(repository, ids: []);
    final actions = container.read(generationActionsProvider);

    await actions.recoverActiveJobs();
    await actions.recoverActiveJobs();

    expect(repository.resumeCalls, 1);
    expect(repository.jobs['stale']!.status, GenerationJobStatus.generating);
    expect(repository.jobs['fresh']!.status, GenerationJobStatus.queued);
    expect(repository.jobs['done']!.status, GenerationJobStatus.failed);
  });

  test('recovery failure is swallowed and left retryable', () async {
    final repository = FakeGenerationRepository()
      ..failNext = const GenerationFailure(
        GenerationFailureCode.network,
        'Offline',
      );
    final container = generationContainer(repository, ids: []);
    final actions = container.read(generationActionsProvider);

    await expectLater(actions.recoverActiveJobs(), completes);
    expect(repository.resumeCalls, 0);
  });

  test(
    'unavailable repository reports configuration instead of faking a job',
    () {
      final container = ProviderContainer(
        overrides: [
          appEnvironmentProvider.overrideWithValue(
            const AppEnvironment(
              firebaseOptions: null,
              supabaseUrl: '',
              supabaseKey: '',
              googleServerClientId: '',
              initializationError: 'not configured',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final repository = container.read(generationRepositoryProvider);

      expect(
        repository.startGeneration(
          projectId: 'p1',
          jobId: 'j1',
          clientRequestId: 'r1',
        ),
        throwsA(
          isA<GenerationFailure>().having(
            (error) => error.code,
            'code',
            GenerationFailureCode.notConfigured,
          ),
        ),
      );
      expect(repository.watchJob('j1'), emitsError(isA<GenerationFailure>()));
    },
  );
}
