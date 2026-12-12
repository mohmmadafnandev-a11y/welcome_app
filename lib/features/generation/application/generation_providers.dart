import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../projects/application/project_providers.dart';
import '../../projects/domain/project.dart';
import '../../projects/domain/project_image.dart';
import '../../projects/domain/project_preferences.dart';
import '../../../services/auth/auth_providers.dart';
import '../../billing/application/billing_providers.dart';
import '../data/generation_failures.dart';
import '../data/generation_repository.dart';
import '../domain/generation_job.dart';
import 'image_export_service.dart';

/// Injectable polling interval. Tests override it; production polls every 3 s.
final generationPollIntervalProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 3),
);

final generationRepositoryProvider = Provider<GenerationRepository>((ref) {
  final environment = ref.watch(appEnvironmentProvider);
  if (!environment.ready) return const _UnavailableGenerationRepository();
  return SupabaseGenerationRepository(
    pollInterval: ref.watch(generationPollIntervalProvider),
  );
});

final imageExportServiceProvider = Provider<ImageExportService>((ref) {
  return DeviceImageExportService(
    repository: ref.watch(projectRepositoryProvider),
  );
});

Duration? _noAutomaticRetry(int retryCount, Object error) => null;

/// Streams one job until it reaches a terminal state. The repository combines
/// Realtime with polling, so a dropped socket still recovers.
final jobViewProvider = StreamProvider.autoDispose
    .family<GenerationJobView, String>((ref, jobId) {
      final repository = ref.watch(generationRepositoryProvider);
      final user = ref.watch(authStateProvider).value;
      if (user == null) {
        return Stream.value(
          GenerationJobView(
            job: GenerationJob.fromMap(const {}),
            outputs: const [],
          ),
        );
      }

      var wasTerminal = false;
      return repository.watchJob(jobId).map((view) {
        if (view.job.isTerminal && !wasTerminal) {
          wasTerminal = true;
          _refreshProjectData(ref, view.job.projectId);
        }
        return view;
      });
    }, retry: _noAutomaticRetry);

/// Recent jobs shown on Home, refreshed while any job is active.
final recentJobsProvider = StreamProvider.autoDispose<List<GenerationJob>>((
  ref,
) {
  final repository = ref.watch(generationRepositoryProvider);
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const <GenerationJob>[]);
  return _pollJobs(
    fetch: () => repository.fetchRecentJobs(),
    interval: ref.watch(generationPollIntervalProvider),
    onTerminal: (jobs) {
      final completed = jobs.where(
        (job) => job.status == GenerationJobStatus.completed,
      );
      if (completed.isNotEmpty) {
        ref.invalidate(activeProjectsProvider);
        ref.invalidate(archivedProjectsProvider);
        ref.invalidate(galleryImagesProvider(ProjectImageKind.generated));
      }
    },
  );
}, retry: _noAutomaticRetry);

/// Jobs for one project, used by the details screen progress card.
final projectJobsProvider = StreamProvider.autoDispose
    .family<List<GenerationJob>, String>((ref, projectId) {
      final repository = ref.watch(generationRepositoryProvider);
      final user = ref.watch(authStateProvider).value;
      if (user == null) return Stream.value(const <GenerationJob>[]);
      return _pollJobs(
        fetch: () => repository.fetchProjectJobs(projectId),
        interval: ref.watch(generationPollIntervalProvider),
        onTerminal: (jobs) {
          if (jobs.any(
            (job) =>
                job.status == GenerationJobStatus.completed ||
                job.status == GenerationJobStatus.partiallyCompleted,
          )) {
            ref.invalidate(projectDetailsProvider(projectId));
            ref.invalidate(activeProjectsProvider);
            ref.invalidate(galleryImagesProvider(ProjectImageKind.generated));
          }
        },
      );
    }, retry: _noAutomaticRetry);

final editHistoryProvider = FutureProvider.autoDispose
    .family<List<ImageEdit>, String>((ref, projectId) async {
      final user = ref.watch(authStateProvider).value;
      if (user == null) return const <ImageEdit>[];
      return ref
          .watch(generationRepositoryProvider)
          .fetchEditHistory(projectId);
    }, retry: _noAutomaticRetry);

final outputForImageProvider = FutureProvider.autoDispose
    .family<GenerationOutput?, String>((ref, imageId) async {
      final user = ref.watch(authStateProvider).value;
      if (user == null) return null;
      return ref
          .watch(generationRepositoryProvider)
          .fetchOutputForImage(imageId);
    }, retry: _noAutomaticRetry);

Stream<List<GenerationJob>> _pollJobs({
  required Future<List<GenerationJob>> Function() fetch,
  required Duration interval,
  required void Function(List<GenerationJob>) onTerminal,
}) {
  late StreamController<List<GenerationJob>> controller;
  Timer? timer;
  var closed = false;
  final previous = <String, GenerationJobStatus>{};

  Future<void> tick() async {
    if (closed) return;
    try {
      final jobs = await fetch();
      if (closed) return;
      for (final job in jobs) {
        final before = previous[job.id];
        previous[job.id] = job.status;
        if (before != null && before.isActive && job.status.isTerminal) {
          onTerminal(jobs);
        }
      }
      controller.add(jobs);
      if (jobs.any((job) => job.isActive)) {
        timer = Timer(interval, tick);
      } else {
        closed = true;
        await controller.close();
      }
    } catch (error, stackTrace) {
      if (!closed) {
        controller.addError(error, stackTrace);
        closed = true;
        await controller.close();
      }
    }
  }

  controller = StreamController<List<GenerationJob>>(
    onListen: tick,
    onCancel: () {
      closed = true;
      timer?.cancel();
    },
  );
  return controller.stream;
}

void _refreshProjectData(Ref ref, String projectId) {
  ref.invalidate(activeProjectsProvider);
  ref.invalidate(archivedProjectsProvider);
  ref.invalidate(projectDetailsProvider(projectId));
  ref.invalidate(galleryImagesProvider(ProjectImageKind.generated));
  ref.invalidate(galleryImagesProvider(ProjectImageKind.uploaded));
  ref.invalidate(recentJobsProvider);
  ref.invalidate(projectJobsProvider(projectId));
  ref.invalidate(billingSummaryProvider);
  ref.invalidate(creditHistoryProvider);
}

class GenerationActions {
  GenerationActions(this._ref);

  final Ref _ref;
  final Set<String> _recovering = <String>{};

  GenerationRepository get _repository =>
      _ref.read(generationRepositoryProvider);
  String Function() get _nextId => _ref.read(idGeneratorProvider);

  Future<GenerationJobView> generate(Project project) async {
    if (project.isArchived) {
      throw const GenerationFailure(
        GenerationFailureCode.validation,
        'Restore this project before generating.',
      );
    }
    final view = await _repository.startGeneration(
      projectId: project.id,
      jobId: _nextId(),
      clientRequestId: _nextId(),
    );
    _invalidate(project.id);
    return view;
  }

  Future<GenerationJobView> edit({
    required ProjectImage image,
    required String instruction,
    required String editId,
    required String jobId,
    required String clientRequestId,
    List<int>? maskPng,
    List<int>? replacementBytes,
    String? replacementMime,
    String? replacementExtension,
  }) async {
    final clean = instruction.trim();
    if (clean.length < 5 || clean.length > 500) {
      throw const GenerationFailure(
        GenerationFailureCode.validation,
        'Describe the change in 5 to 500 characters.',
      );
    }
    String? maskPath;
    String? replacementPath;
    if (maskPng != null && maskPng.isNotEmpty) {
      maskPath = await _repository.uploadEditAsset(
        projectId: image.projectId,
        editId: editId,
        kind: 'mask',
        bytes: Uint8List.fromList(maskPng),
        mimeType: 'image/png',
      );
    }
    if (replacementBytes != null && replacementBytes.isNotEmpty) {
      if (!const {
        'image/png',
        'image/jpeg',
        'image/webp',
      }.contains(replacementMime)) {
        throw const GenerationFailure(
          GenerationFailureCode.validation,
          'Choose a PNG, JPEG or WebP replacement image.',
        );
      }
      replacementPath = await _repository.uploadEditAsset(
        projectId: image.projectId,
        editId: editId,
        kind: 'replacement',
        bytes: Uint8List.fromList(replacementBytes),
        mimeType: replacementMime!,
      );
    }

    final view = await _repository.startEdit(
      projectId: image.projectId,
      jobId: jobId,
      clientRequestId: clientRequestId,
      parentImageId: image.id,
      instruction: clean,
      mode: 'whole_image',
      maskPath: maskPath,
      replacementPath: replacementPath,
    );
    _invalidate(image.projectId);
    return view;
  }

  Future<GenerationJobView> retryJob(GenerationJob job) async {
    final view = await _repository.retryJob(job.id);
    _invalidate(job.projectId);
    return view;
  }

  Future<GenerationJobView> retryOutput(
    GenerationJob job,
    GenerationOutput output,
  ) async {
    final view = await _repository.retryJob(job.id, outputId: output.id);
    _invalidate(job.projectId);
    return view;
  }

  Future<GenerationJobView> cancelJob(GenerationJob job) async {
    final view = await _repository.cancelJob(job.id);
    _invalidate(job.projectId);
    return view;
  }

  Future<GenerationJobView> resume(GenerationJob job) async {
    final view = await _repository.resumeJob(job.id);
    _invalidate(job.projectId);
    return view;
  }

  Future<void> keepEdit({
    required String editId,
    required String projectId,
  }) async {
    await _repository.keepEdit(editId);
    _invalidate(projectId);
  }

  /// Called when Home opens. Resumes active jobs whose worker has not updated
  /// them for a while, which recovers jobs after an app or function restart.
  Future<void> recoverActiveJobs() async {
    try {
      final jobs = await _repository.fetchRecentJobs();
      final now = DateTime.now();
      for (final job in jobs) {
        if (!job.isActive) continue;
        if (now.difference(job.updatedAt) < const Duration(seconds: 45)) {
          continue;
        }
        if (!_recovering.add(job.id)) continue;
        try {
          await _repository.resumeJob(job.id);
        } catch (_) {
          _recovering.remove(job.id);
        }
      }
    } catch (_) {
      // Recovery is best effort; the job cards expose explicit retry actions.
    }
  }

  void _invalidate(String projectId) {
    _ref.invalidate(activeProjectsProvider);
    _ref.invalidate(archivedProjectsProvider);
    _ref.invalidate(projectDetailsProvider(projectId));
    _ref.invalidate(galleryImagesProvider(ProjectImageKind.generated));
    _ref.invalidate(recentJobsProvider);
    _ref.invalidate(projectJobsProvider(projectId));
    _ref.invalidate(billingSummaryProvider);
    _ref.invalidate(creditHistoryProvider);
  }
}

final generationActionsProvider = Provider<GenerationActions>(
  (ref) => GenerationActions(ref),
);

class _UnavailableGenerationRepository implements GenerationRepository {
  const _UnavailableGenerationRepository();

  static const GenerationFailure _failure = GenerationFailure(
    GenerationFailureCode.notConfigured,
    'Generation is not configured for this build.',
  );

  @override
  Future<GenerationJobView> startGeneration({
    required String projectId,
    required String jobId,
    required String clientRequestId,
  }) async => throw _failure;

  @override
  Future<GenerationJobView> startEdit({
    required String projectId,
    required String jobId,
    required String clientRequestId,
    required String parentImageId,
    required String instruction,
    required String mode,
    String? maskPath,
    String? replacementPath,
  }) async => throw _failure;

  @override
  Future<GenerationJobView> fetchJob(String jobId) async => throw _failure;

  @override
  Future<List<GenerationJob>> fetchRecentJobs({int limit = 20}) async =>
      throw _failure;

  @override
  Future<List<GenerationJob>> fetchProjectJobs(
    String projectId, {
    int limit = 10,
  }) async => throw _failure;

  @override
  Future<GenerationJobView> resumeJob(String jobId) async => throw _failure;

  @override
  Future<GenerationJobView> retryJob(String jobId, {String? outputId}) async =>
      throw _failure;

  @override
  Future<GenerationJobView> cancelJob(String jobId) async => throw _failure;

  @override
  Future<List<ImageEdit>> fetchEditHistory(
    String projectId, {
    int limit = 50,
  }) async => throw _failure;

  @override
  Future<GenerationOutput?> fetchOutputForImage(String imageId) async =>
      throw _failure;

  @override
  Future<void> keepEdit(String editId) async => throw _failure;

  @override
  Future<String> uploadEditAsset({
    required String projectId,
    required String editId,
    required String kind,
    required Uint8List bytes,
    required String mimeType,
  }) async => throw _failure;

  @override
  Stream<GenerationJobView> watchJob(String jobId) => Stream.error(_failure);
}
