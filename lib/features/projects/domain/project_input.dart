import 'package:flutter/foundation.dart';

import 'project_preferences.dart';

/// User-editable project fields.
@immutable
class ProjectInput {
  const ProjectInput({
    required this.videoTitle,
    required this.videoDescription,
    required this.keywords,
    required this.thumbnailDescription,
    required this.style,
    this.customStyleText = '',
    required this.aspectRatio,
    required this.imageQuantity,
  });

  const ProjectInput.empty()
    : videoTitle = '',
      videoDescription = '',
      keywords = const [],
      thumbnailDescription = '',
      style = ProjectStyle.cinematic,
      customStyleText = '',
      aspectRatio = AspectRatioChoice.landscape,
      imageQuantity = 1;

  final String videoTitle;
  final String videoDescription;
  final List<String> keywords;
  final String thumbnailDescription;
  final ProjectStyle style;
  final String customStyleText;
  final AspectRatioChoice aspectRatio;
  final int imageQuantity;

  ProjectInput copyWith({
    String? videoTitle,
    String? videoDescription,
    List<String>? keywords,
    String? thumbnailDescription,
    ProjectStyle? style,
    String? customStyleText,
    AspectRatioChoice? aspectRatio,
    int? imageQuantity,
  }) {
    return ProjectInput(
      videoTitle: videoTitle ?? this.videoTitle,
      videoDescription: videoDescription ?? this.videoDescription,
      keywords: keywords ?? this.keywords,
      thumbnailDescription: thumbnailDescription ?? this.thumbnailDescription,
      style: style ?? this.style,
      customStyleText: customStyleText ?? this.customStyleText,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      imageQuantity: imageQuantity ?? this.imageQuantity,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'video_title': videoTitle.trim(),
      'video_description': videoDescription.trim(),
      'keywords': normalizeKeywords(keywords),
      'thumbnail_description': thumbnailDescription.trim(),
      'style': style.storageValueWith(customStyleText),
      'aspect_ratio': aspectRatio.storageValue,
      'image_quantity': imageQuantity,
    };
  }
}

const int maxKeywords = 20;
const int maxKeywordLength = 40;
const int maxReferencesPerProject = 20;

/// Trims, de-duplicates case-insensitively and enforces the keyword limits.
List<String> normalizeKeywords(Iterable<String> values) {
  final seen = <String>{};
  final result = <String>[];
  for (final value in values) {
    var keyword = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (keyword.isEmpty) continue;
    if (keyword.length > maxKeywordLength) {
      keyword = keyword.substring(0, maxKeywordLength).trim();
    }
    final key = keyword.toLowerCase();
    if (seen.add(key)) result.add(keyword);
    if (result.length >= maxKeywords) break;
  }
  return result;
}

/// Adds one keyword if valid. Returns null when accepted, or a user message.
String? addKeyword(List<String> keywords, String raw) {
  final keyword = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (keyword.isEmpty) return null;
  if (keyword.length > maxKeywordLength) {
    return 'Keywords must be $maxKeywordLength characters or fewer.';
  }
  if (keywords.length >= maxKeywords) {
    return 'You can add up to $maxKeywords keywords.';
  }
  if (keywords.any((item) => item.toLowerCase() == keyword.toLowerCase())) {
    return 'That keyword is already added.';
  }
  keywords.add(keyword);
  return null;
}
