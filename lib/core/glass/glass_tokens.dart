import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// How much optical work a glass surface is allowed to perform.
///
/// `full` is the designed material, `reduced` lowers blur cost on weaker
/// devices, and `off` renders a solid surface for accessibility or extreme
/// performance constraints. Layout is identical in all three modes.
enum GlassQuality { full, reduced, off }

abstract final class GlassStyles {
  static double blurSigma(GlassQuality quality) {
    return switch (quality) {
      GlassQuality.full => 18,
      GlassQuality.reduced => 10,
      GlassQuality.off => 0,
    };
  }

  static Color tint(ScColors colors, GlassQuality quality) {
    final isDark = colors.canvas.computeLuminance() < 0.5;
    if (isDark) {
      return quality == GlassQuality.full
          ? const Color(0xB31B1B1D)
          : const Color(0xD91B1B1D);
    }
    return quality == GlassQuality.full
        ? const Color(0xB3FFFFFF)
        : const Color(0xD9FFFFFF);
  }

  static Color tintSecondary(ScColors colors, GlassQuality quality) {
    final isDark = colors.canvas.computeLuminance() < 0.5;
    if (isDark) {
      return quality == GlassQuality.full
          ? const Color(0x8A0E0E10)
          : const Color(0xB30E0E10);
    }
    return quality == GlassQuality.full
        ? const Color(0x8AF4F4F2)
        : const Color(0xB3F4F4F2);
  }

  static Color highlight(ScColors colors) {
    final isDark = colors.canvas.computeLuminance() < 0.5;
    return (isDark ? Colors.white : Colors.black).withValues(alpha: 0.16);
  }

  static Color border(ScColors colors) {
    final isDark = colors.canvas.computeLuminance() < 0.5;
    return (isDark ? Colors.white : Colors.black).withValues(alpha: 0.14);
  }
}
