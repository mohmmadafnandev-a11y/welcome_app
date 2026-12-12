import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Builds the StillCraft [ThemeData] for a given brightness.
///
/// Material seed colours are intentionally not used: every colour comes from
/// the Stitch-derived tokens in [ScColors].
ThemeData scTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final colors = isDark ? ScColors.dark : ScColors.light;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: colors.primary,
    onPrimary: colors.onPrimary,
    secondary: colors.onSurfaceVariant,
    onSecondary: colors.canvas,
    error: colors.error,
    onError: colors.onError,
    surface: colors.surface,
    onSurface: colors.onSurface,
  );

  final base = ThemeData(
    brightness: brightness,
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: AppTypography.fontFamily,
    fontFamilyFallback: const ['Roboto'],
    splashFactory: InkRipple.splashFactory,
  );

  return base.copyWith(
    scaffoldBackgroundColor: colors.canvas,
    canvasColor: colors.canvas,
    cardColor: colors.surface,
    dividerColor: colors.outlineVariant.withValues(alpha: 0.6),
    textTheme: AppTypography.textTheme(colors),
    iconTheme: IconThemeData(color: colors.onSurfaceVariant, size: 22),
    extensions: <ThemeExtension<dynamic>>[colors],
    splashColor: colors.onSurface.withValues(alpha: 0.06),
    highlightColor: colors.onSurface.withValues(alpha: 0.04),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.canvas,
      surfaceTintColor: Colors.transparent,
      foregroundColor: colors.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: AppTypography.textTheme(colors).titleLarge,
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant.withValues(alpha: 0.6),
      thickness: 1,
      space: 1,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: colors.primary,
      contentTextStyle: AppTypography.textTheme(colors).bodyMedium
          ?.copyWith(color: colors.onPrimary),
      insetPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.onSurfaceVariant,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: colors.onSurfaceVariant,
      textColor: colors.onSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    ),
  );
}
