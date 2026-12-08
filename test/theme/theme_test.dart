import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/theme/app_colors.dart';
import 'package:stillcraft/core/theme/app_theme.dart';

void main() {
  test('dark theme uses the Stitch graphite palette', () {
    final theme = scTheme(Brightness.dark);
    expect(theme.scaffoldBackgroundColor, ScColors.dark.canvas);
    expect(theme.extension<ScColors>(), same(ScColors.dark));
    expect(theme.textTheme.bodyLarge?.fontFamily, 'Inter');
    expect(theme.colorScheme.primary, ScColors.dark.primary);
  });

  test('light theme uses the supplied light palette', () {
    final theme = scTheme(Brightness.light);
    expect(theme.scaffoldBackgroundColor, ScColors.light.canvas);
    expect(theme.extension<ScColors>(), same(ScColors.light));
    expect(theme.colorScheme.onSurface, ScColors.light.onSurface);
  });

  test('palette lerp produces intermediate colours', () {
    final mixed = ScColors.dark.lerp(ScColors.light, 0.5);
    expect(mixed.canvas, isNot(ScColors.dark.canvas));
    expect(mixed.canvas, isNot(ScColors.light.canvas));
  });
}
