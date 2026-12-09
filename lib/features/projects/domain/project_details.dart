import 'package:flutter/foundation.dart';

import 'project.dart';
import 'project_image.dart';

/// A project plus all of its stored images, loaded together for details/edit.
@immutable
class ProjectDetails {
  const ProjectDetails({required this.project, required this.images});

  final Project project;
  final List<ProjectImage> images;

  List<ProjectImage> get generatedImages =>
      images.where((image) => image.isGenerated).toList(growable: false);

  List<ProjectImage> get referenceImages =>
      images.where((image) => image.isReference).toList(growable: false);

  String? get previewPath {
    if (project.hasPreview) return project.coverImagePath;
    final generated = generatedImages;
    return generated.isEmpty ? null : generated.first.storagePath;
  }
}
