import 'package:flutter/foundation.dart';

import '../../projects/domain/project_preferences.dart';

/// A resolved style choice returned by the picker and persisted with a project.
@immutable
class StyleSelection {
  const StyleSelection({required this.style, this.customText = ''});

  final ProjectStyle style;
  final String customText;

  String get label {
    if (style == ProjectStyle.custom) {
      final text = customText.trim();
      return text.isEmpty ? 'Custom' : text;
    }
    return style.label;
  }
}

const int minCustomStyleLength = 3;
const int maxCustomStyleLength = 120;

/// Returns a user-facing error, or null when the custom direction is valid.
String? validateCustomStyle(String value) {
  final text = value.trim();
  if (text.length < minCustomStyleLength) {
    return 'Describe your style in at least $minCustomStyleLength characters.';
  }
  if (text.length > maxCustomStyleLength) {
    return 'Keep your style under $maxCustomStyleLength characters.';
  }
  return null;
}
