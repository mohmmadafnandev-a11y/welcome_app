import '../domain/project_image.dart';
import '../domain/project_preferences.dart';
import '../domain/reference_file.dart';

enum ReferenceUploadState { pending, uploading, uploaded, failed }

/// A reference chosen in the editor but not necessarily uploaded yet.
///
/// The id is generated once and reused on retry, so storage paths and database
/// rows stay idempotent across failed attempts.
class PendingReference {
  PendingReference({
    required this.id,
    required this.file,
    required this.category,
    this.state = ReferenceUploadState.pending,
    this.error,
    this.uploadedImage,
  });

  final String id;
  final ReferenceFile file;
  ReferenceCategory category;
  ReferenceUploadState state;
  String? error;
  ProjectImage? uploadedImage;

  bool get isBusy => state == ReferenceUploadState.uploading;
  bool get isFailed => state == ReferenceUploadState.failed;
  bool get isUploaded => state == ReferenceUploadState.uploaded;
}
