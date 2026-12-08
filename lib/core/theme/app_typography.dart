import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Inter-based type hierarchy from the StillCraft design system.
abstract final class AppTypography {
  static const String fontFamily = 'Inter';

  static TextTheme textTheme(ScColors colors) {
    TextStyle style({
      required double size,
      required double height,
      required FontWeight weight,
      double letterSpacing = 0,
      Color? color,
    }) {
      return TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: const ['Roboto'],
        fontSize: size,
        height: height / size,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color ?? colors.onSurface,
      );
    }

    return TextTheme(
      displayLarge: style(
        size: 40,
        height: 48,
        weight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      displayMedium: style(
        size: 32,
        height: 40,
        weight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      headlineLarge: style(
        size: 28,
        height: 34,
        weight: FontWeight.w600,
        letterSpacing: -0.3,
      ),
      headlineMedium: style(
        size: 24,
        height: 30,
        weight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      headlineSmall: style(size: 20, height: 26, weight: FontWeight.w600),
      titleLarge: style(size: 20, height: 26, weight: FontWeight.w600),
      titleMedium: style(size: 16, height: 22, weight: FontWeight.w600),
      titleSmall: style(size: 14, height: 20, weight: FontWeight.w600),
      bodyLarge: style(size: 16, height: 24, weight: FontWeight.w400),
      bodyMedium: style(size: 14, height: 20, weight: FontWeight.w400),
      bodySmall: style(
        size: 12,
        height: 16,
        weight: FontWeight.w400,
        color: colors.onSurfaceVariant,
      ),
      labelLarge: style(size: 14, height: 18, weight: FontWeight.w600),
      labelMedium: style(
        size: 12,
        height: 16,
        weight: FontWeight.w500,
        letterSpacing: 0.2,
      ),
      labelSmall: style(
        size: 11,
        height: 14,
        weight: FontWeight.w500,
        letterSpacing: 0.3,
        color: colors.onSurfaceVariant,
      ),
    );
  }

  /// Numeric style with tabular figures for dimensions and counts.
  static TextStyle tabular(TextStyle base) {
    return base.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  }
}
