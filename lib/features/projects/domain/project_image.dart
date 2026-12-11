import 'package:flutter/foundation.dart';

import 'project_preferences.dart';

/// A single stored image belonging to a project.
///
/// Uploaded references and future generated thumbnails share this table but
/// always keep distinct [kind] metadata and separate storage folders.
@immutable
class ProjectImage {
  const ProjectImage({
    required this.id,
    required this.projectId,
    required this.ownerUid,
    required this.kind,
    required this.category,
    required this.storagePath,
    required this.mimeType,
    required this.sizeBytes,
    required this.width,
    required this.height,
    required this.originalName,
    required this.createdAt,
    required this.projectTitle,
    required this.projectArchived,
    this.parentImageId,
  });

  final String id;
  final String projectId;
  final String ownerUid;
  final ProjectImageKind kind;
  final ReferenceCategory? category;
  final String storagePath;
  final String mimeType;
  final int? sizeBytes;
  final int? width;
  final int? height;
  final String originalName;
  final DateTime? createdAt;

  /// Set when this generated image is the result of editing another image.
  final String? parentImageId;

  /// Present when the image was fetched with its project relation.
  final String? projectTitle;
  final bool? projectArchived;

  bool get isGenerated => kind == ProjectImageKind.generated;
  bool get isReference => kind == ProjectImageKind.uploaded;
  bool get isArchivedProject => projectArchived == true;

  String get typeLabel =>
      isGenerated ? 'Generated thumbnail' : 'Reference image';

  String get projectDisplayTitle {
    final title = projectTitle?.trim() ?? '';
    return title.isEmpty ? 'Untitled thumbnail' : title;
  }

  String get resolutionLabel {
    if (width == null || height == null) return 'Unknown size';
    return '$width × $height';
  }

  factory ProjectImage.fromMap(
    Map<String, dynamic> map, {
    String? projectTitle,
    bool? projectArchived,
  }) {
    final nestedProject = map['project'];
    Map<String, dynamic>? projectMap;
    if (nestedProject is Map) {
      projectMap = Map<String, dynamic>.from(nestedProject);
    }

    return ProjectImage(
      id: map['id'] as String,
      projectId: (map['project_id'] as String?) ?? '',
      ownerUid: (map['firebase_uid'] as String?) ?? '',
      kind: ProjectImageKind.fromStorage(map['kind']),
      category: map['category'] == null
          ? null
          : ReferenceCategory.fromStorage(map['category']),
      storagePath: (map['storage_path'] as String?) ?? '',
      mimeType: (map['mime_type'] as String?) ?? 'image/jpeg',
      sizeBytes: _parseInt(map['size_bytes']),
      width: _parseInt(map['width']),
      height: _parseInt(map['height']),
      originalName: (map['original_name'] as String?) ?? '',
      createdAt: _parseDate(map['created_at']),
      projectTitle:
          projectTitle ??
          (projectMap?['video_title'] as String?) ??
          (map['project_title'] as String?),
      projectArchived:
          projectArchived ??
          (projectMap?['archived_at'] != null ? true : false),
      parentImageId: _parseNullableString(map['parent_image_id']),
    );
  }

  ProjectImage copyWith({ReferenceCategory? category}) {
    return ProjectImage(
      id: id,
      projectId: projectId,
      ownerUid: ownerUid,
      kind: kind,
      category: category ?? this.category,
      storagePath: storagePath,
      mimeType: mimeType,
      sizeBytes: sizeBytes,
      width: width,
      height: height,
      originalName: originalName,
      createdAt: createdAt,
      projectTitle: projectTitle,
      projectArchived: projectArchived,
      parentImageId: parentImageId,
    );
  }

  static String? _parseNullableString(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static int? _parseInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('${value ?? ''}');
  }

  static DateTime? _parseDate(Object? value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }
}
