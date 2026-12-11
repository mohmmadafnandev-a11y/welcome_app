import '../domain/project.dart';
import '../domain/project_details.dart';
import '../domain/project_image.dart';
import '../domain/project_input.dart';
import '../domain/project_preferences.dart';
import '../domain/reference_file.dart';

/// Persistence boundary for projects, their images and private storage.
///
/// Implementations must derive the owner from the authenticated session. No
/// method accepts a caller-supplied owner id.
abstract class ProjectRepository {
  Future<List<Project>> fetchActiveProjects();

  Future<List<Project>> fetchArchivedProjects();

  Future<Project?> fetchProject(String projectId);

  Future<ProjectDetails?> fetchProjectDetails(String projectId);

  Future<List<ProjectImage>> fetchGalleryImages(ProjectImageKind kind);

  Future<ProjectImage?> fetchImage(String imageId);

  /// Idempotent on [projectId] so retrying a timed-out submit cannot create a
  /// second project.
  Future<Project> createProject({
    required String projectId,
    required ProjectInput input,
  });

  Future<Project> updateProject({
    required String projectId,
    required ProjectInput input,
  });

  /// Copies metadata, preferences and stored images server-side.
  Future<Project> duplicateProject({
    required String projectId,
    required String newProjectId,
    required String title,
  });

  Future<void> archiveProject(String projectId);

  Future<void> unarchiveProject(String projectId);

  /// Removes the database rows and then attempts storage cleanup.
  Future<void> deleteProject(String projectId);

  /// Uploads to private storage and inserts the metadata row. The file is
  /// removed again if the metadata insert fails.
  Future<ProjectImage> uploadReference({
    required String projectId,
    required String imageId,
    required ReferenceFile file,
    required ReferenceCategory category,
  });

  Future<ProjectImage> updateImageCategory({
    required String imageId,
    required ReferenceCategory category,
  });

  Future<void> deleteImage(String imageId);

  /// A short-lived signed URL for a private storage object.
  Future<String> createSignedUrl(String storagePath);
}
