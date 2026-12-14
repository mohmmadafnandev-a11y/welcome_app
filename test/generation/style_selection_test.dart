import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/features/generation/domain/style_selection.dart';
import 'package:stillcraft/features/projects/domain/project_preferences.dart';

void main() {
  test('custom style validation enforces the 3 to 120 character range', () {
    expect(validateCustomStyle(''), isNotNull);
    expect(validateCustomStyle('  ab  '), isNotNull);
    expect(validateCustomStyle('abc'), isNull);
    expect(validateCustomStyle('  soft pastel paper-cut  '), isNull);
    expect(validateCustomStyle('a' * minCustomStyleLength), isNull);
    expect(validateCustomStyle('a' * maxCustomStyleLength), isNull);
    expect(validateCustomStyle('a' * (maxCustomStyleLength + 1)), isNotNull);
  });

  test('selection label reflects preset and custom choices', () {
    expect(const StyleSelection(style: ProjectStyle.gaming).label, 'Gaming');
    expect(
      const StyleSelection(
        style: ProjectStyle.custom,
        customText: '  neon paper craft  ',
      ).label,
      'neon paper craft',
    );
    expect(
      const StyleSelection(style: ProjectStyle.custom, customText: '   ').label,
      'Custom',
    );
  });
}
