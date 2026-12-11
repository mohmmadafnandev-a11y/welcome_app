import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../services/auth/auth_providers.dart';
import '../data/project_failures.dart';
import '../data/project_repository.dart';
import '../data/supabase_project_repository.dart';
import '../domain/project.dart';
import '../domain/project_details.dart';
import '../domain/project_image.dart';
import '../domain/project_input.dart';
import '../domain/project_preferences.dart';
import '../domain/reference_file.dart';
import 'image_picker_service.dart';

/// Injectable id generator. Tests override it for deterministic ids.
final idGeneratorProvider = Provider<String Function()>(
  (ref) => const Uuid().v4,
);

final imagePickerServiceProvider = Provider<ImagePickerService>(
  (ref) => DeviceImagePickerService(),
);

final projectRepositoryProvider = Provider<ProjectRepository>((ref) {
  final environment = ref.watch(appEnvironmentProvider);
  if (!environment.ready) return const _UnavailableProjectRepository();
  return SupabaseProjectRepository();
});

/// Data providers surface failures immediately so the UI can show a truthful
/// error state with an explicit retry action. Riverpod's automatic backoff
/// would otherwise hide the failure for up to ~30 seconds.
Duration? _noAutomaticRetry(int retryCount, Object error) => null;

final activeProjectsProvider = FutureProvider<List<Project>>((ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return const [];
  return ref.watch(projectRepositoryProvider).fetchActiveProjects();
}, retry: _noAutomaticRetry);

final archivedProjectsProvider = FutureProvider<List<Project>>((ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return const [];
  return ref.watch(projectRepositoryProvider).fetchArchivedProjects();
}, retry: _noAutomaticRetry);

final galleryImagesProvider = FutureProvider.autoDispose
    .family<List<ProjectImage>, ProjectImageKind>((ref, kind) async {
      final user = ref.watch(authStateProvider).value;
      if (user == null) return const [];
      return ref.watch(projectRepositoryProvider).fetchGalleryImages(kind);
    }, retry: _noAutomaticRetry);

final projectDetailsProvider = FutureProvider.autoDispose
    .family<ProjectDetails?, String>((ref, projectId) async {
      final user = ref.watch(authStateProvider).value;
      if (user == null) return null;
      return ref
          .watch(projectRepositoryProvider)
          .fetchProjectDetails(projectId);
    }, retry: _noAutomaticRetry);

final projectImageProvider = FutureProvider.autoDispose
    .family<ProjectImage?, String>((ref, imageId) async {
      final user = ref.watch(authStateProvider).value;
      if (user == null) return null;
      return ref.watch(projectRepositoryProvider).fetchImage(imageId);
    }, retry: _noAutomaticRetry);

final signedUrlProvider = FutureProvider.autoDispose.family<String, String>((
  ref,
  storagePath,
) async {
  return ref.watch(projectRepositoryProvider).createSignedUrl(storagePath);
}, retry: _noAutomaticRetry);

class ProjectActions {
  ProjectActions(this._ref);

  final Ref _ref;

  ProjectRepository get _repository => _ref.read(projectRepositoryProvider);
  String Function() get _nextId => _ref.read(idGeneratorProvider);

  Future<Project> createProject({
    required String projectId,
    required ProjectInput input,
  }) async {
    final project = await _repository.createProject(
      projectId: projectId,
      input: input,
    );
    _invalidateLists();
    return project;
  }

  Future<Project> updateProject({
    required String projectId,
    required ProjectInput input,
  }) async {
    final project = await _repository.updateProject(
      projectId: projectId,
      input: input,
    );
    _invalidateLists();
    _ref.invalidate(projectDetailsProvider(projectId));
    return project;
  }

  Future<Project> duplicateProject(
    Project project, {
    required String title,
  }) async {
    final duplicate = await _repository.duplicateProject(
      projectId: project.id,
      newProjectId: _nextId(),
      title: title,
    );
    _invalidateLists();
    return duplicate;
  }

  Future<void> archiveProject(String projectId) async {
    await _repository.archiveProject(projectId);
    _invalidateLists();
    _ref.invalidate(projectDetailsProvider(projectId));
  }

  Future<void> unarchiveProject(String projectId) async {
    await _repository.unarchiveProject(projectId);
    _invalidateLists();
    _ref.invalidate(projectDetailsProvider(projectId));
  }

  Future<void> deleteProject(String projectId) async {
    await _repository.deleteProject(projectId);
    _invalidateLists();
    _invalidateGallery();
    _ref.invalidate(projectDetailsProvider(projectId));
  }

  Future<ProjectImage> uploadReference({
    required String projectId,
    required String imageId,
    required ReferenceFile file,
    required ReferenceCategory category,
  }) async {
    final image = await _repository.uploadReference(
      projectId: projectId,
      imageId: imageId,
      file: file,
      category: category,
    );
    _invalidateGallery();
    return image;
  }

  Future<ProjectImage> updateImageCategory({
    required ProjectImage image,
    required ReferenceCategory category,
  }) async {
    final updated = await _repository.updateImageCategory(
      imageId: image.id,
      category: category,
    );
    _ref.invalidate(projectDetailsProvider(image.projectId));
    _invalidateGallery();
    return updated;
  }

  Future<void> deleteImage(ProjectImage image) async {
    await _repository.deleteImage(image.id);
    _ref.invalidate(projectDetailsProvider(image.projectId));
    _invalidateGallery();
  }

  void refreshActive() {
    _invalidateLists();
  }

  void _invalidateLists() {
    _ref.invalidate(activeProjectsProvider);
    _ref.invalidate(archivedProjectsProvider);
  }

  void _invalidateGallery() {
    _ref.invalidate(galleryImagesProvider(ProjectImageKind.generated));
    _ref.invalidate(galleryImagesProvider(ProjectImageKind.uploaded));
  }
}

final projectActionsProvider = Provider<ProjectActions>(
  (ref) => ProjectActions(ref),
);

/// Truthful failure when the build has no backend configuration. It never
/// returns empty fake data that could be mistaken for a real project list.
class _UnavailableProjectRepository implements ProjectRepository {
  const _UnavailableProjectRepository();

  static const ProjectFailure _failure = ProjectFailure(
    ProjectFailureCode.notConfigured,
    'Project storage is not configured for this build.',
  );

  @override
  Future<List<Project>> fetchActiveProjects() async => throw _failure;

  @override
  Future<List<Project>> fetchArchivedProjects() async => throw _failure;

  @override
  Future<Project?> fetchProject(String projectId) async => throw _failure;

  @override
  Future<ProjectDetails?> fetchProjectDetails(String projectId) async =>
      throw _failure;

  @override
  Future<List<ProjectImage>> fetchGalleryImages(ProjectImageKind kind) async =>
      throw _failure;

  @override
  Future<ProjectImage?> fetchImage(String imageId) async => throw _failure;

  @override
  Future<Project> createProject({
    required String projectId,
    required ProjectInput input,
  }) async => throw _failure;

  @override
  Future<Project> updateProject({
    required String projectId,
    required ProjectInput input,
  }) async => throw _failure;

  @override
  Future<Project> duplicateProject({
    required String projectId,
    required String newProjectId,
    required String title,
  }) async => throw _failure;

  @override
  Future<void> archiveProject(String projectId) async => throw _failure;

  @override
  Future<void> unarchiveProject(String projectId) async => throw _failure;

  @override
  Future<void> deleteProject(String projectId) async => throw _failure;

  @override
  Future<ProjectImage> uploadReference({
    required String projectId,
    required String imageId,
    required ReferenceFile file,
    required ReferenceCategory category,
  }) async => throw _failure;

  @override
  Future<ProjectImage> updateImageCategory({
    required String imageId,
    required ReferenceCategory category,
  }) async => throw _failure;

  @override
  Future<void> deleteImage(String imageId) async => throw _failure;

  @override
  Future<String> createSignedUrl(String storagePath) async => throw _failure;
}
