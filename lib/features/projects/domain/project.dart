import 'package:flutter/foundation.dart';

import 'project_preferences.dart';

/// A persisted thumbnail project owned by one Firebase user.
@immutable
class Project {
  const Project({
    required this.id,
    required this.ownerUid,
    required this.videoTitle,
    required this.videoDescription,
    required this.keywords,
    required this.thumbnailDescription,
    required this.style,
    this.customStyleText = '',
    required this.aspectRatio,
    required this.imageQuantity,
    required this.status,
    required this.coverImagePath,
    required this.archivedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String ownerUid;
  final String videoTitle;
  final String videoDescription;
  final List<String> keywords;
  final String thumbnailDescription;
  final ProjectStyle style;
  final String customStyleText;
  final AspectRatioChoice aspectRatio;
  final int imageQuantity;
  final String status;
  final String? coverImagePath;
  final DateTime? archivedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isArchived => archivedAt != null;
  bool get isDraft => status == 'draft';
  bool get hasPreview => (coverImagePath ?? '').isNotEmpty;

  String get displayTitle {
    final title = videoTitle.trim();
    return title.isEmpty ? 'Untitled thumbnail' : title;
  }

  String get statusLabel {
    switch (status) {
      case 'draft':
        return 'Draft';
      case 'generated':
        return 'Generated';
      default:
        final value = status.trim();
        return value.isEmpty
            ? 'Draft'
            : value[0].toUpperCase() + value.substring(1);
    }
  }

  String get quantityLabel => '${imageQuantity}X';
  String get styleLabel {
    final custom = customStyleText.trim();
    if (style == ProjectStyle.custom && custom.isNotEmpty) {
      return custom.length <= 28 ? custom : '${custom.substring(0, 28)}…';
    }
    return style.label;
  }

  /// The exact value written to `projects.style`.
  String get styleStorageValue => style.storageValueWith(customStyleText);

  String get aspectRatioLabel => aspectRatio.label;

  factory Project.fromMap(Map<String, dynamic> map) {
    return Project(
      id: map['id'] as String,
      ownerUid: (map['firebase_uid'] as String?) ?? '',
      videoTitle: (map['video_title'] as String?) ?? '',
      videoDescription: (map['video_description'] as String?) ?? '',
      keywords: _parseKeywords(map['keywords']),
      thumbnailDescription: (map['thumbnail_description'] as String?) ?? '',
      style: ProjectStyle.fromStorage(map['style']),
      customStyleText: ProjectStyle.customTextFromStorage(map['style']),
      aspectRatio: AspectRatioChoice.fromStorage(map['aspect_ratio']),
      imageQuantity: _parseQuantity(map['image_quantity']),
      status: (map['status'] as String?)?.trim().isNotEmpty == true
          ? map['status'] as String
          : 'draft',
      coverImagePath: _parseNullableString(map['cover_image_path']),
      archivedAt: _parseDate(map['archived_at']),
      createdAt: _parseDate(map['created_at']) ?? DateTime.now().toUtc(),
      updatedAt: _parseDate(map['updated_at']) ?? DateTime.now().toUtc(),
    );
  }

  Project copyWith({
    String? videoTitle,
    String? videoDescription,
    List<String>? keywords,
    String? thumbnailDescription,
    ProjectStyle? style,
    String? customStyleText,
    AspectRatioChoice? aspectRatio,
    int? imageQuantity,
    String? status,
    String? coverImagePath,
    bool clearCoverImagePath = false,
    DateTime? archivedAt,
    bool clearArchivedAt = false,
    DateTime? updatedAt,
  }) {
    return Project(
      id: id,
      ownerUid: ownerUid,
      videoTitle: videoTitle ?? this.videoTitle,
      videoDescription: videoDescription ?? this.videoDescription,
      keywords: keywords ?? this.keywords,
      thumbnailDescription: thumbnailDescription ?? this.thumbnailDescription,
      style: style ?? this.style,
      customStyleText: customStyleText ?? this.customStyleText,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      imageQuantity: imageQuantity ?? this.imageQuantity,
      status: status ?? this.status,
      coverImagePath: clearCoverImagePath
          ? null
          : (coverImagePath ?? this.coverImagePath),
      archivedAt: clearArchivedAt ? null : (archivedAt ?? this.archivedAt),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static List<String> _parseKeywords(Object? value) {
    if (value is Iterable) {
      return value
          .map((item) => item?.toString().trim() ?? '')
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }
    if (value is String && value.trim().isNotEmpty) {
      return value
          .split(',')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }
    return const [];
  }

  static int _parseQuantity(Object? value) {
    final parsed = value is int ? value : int.tryParse('${value ?? ''}');
    if (parsed == null) return 1;
    return parsed.clamp(1, 5);
  }

  static String? _parseNullableString(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static DateTime? _parseDate(Object? value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }
}

/// Client-side ownership guard. The database enforces the same rule through
/// RLS; this prevents acting on stale UI state across account changes.
bool ownsProject(Project project, String? uid) {
  return uid != null && uid.isNotEmpty && project.ownerUid == uid;
}
