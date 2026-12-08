import 'package:flutter/material.dart';

/// StillCraft colour tokens, derived from the supplied Stitch designs.
///
/// Exposed as a [ThemeExtension] so widgets can read the active palette
/// without branching on brightness everywhere.
@immutable
class ScColors extends ThemeExtension<ScColors> {
  const ScColors({
    required this.canvas,
    required this.surfaceLowest,
    required this.surfaceLow,
    required this.surface,
    required this.surfaceHigh,
    required this.surfaceHighest,
    required this.outline,
    required this.outlineVariant,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.primary,
    required this.onPrimary,
    required this.error,
    required this.onError,
    required this.errorContainer,
  });

  final Color canvas;
  final Color surfaceLowest;
  final Color surfaceLow;
  final Color surface;
  final Color surfaceHigh;
  final Color surfaceHighest;
  final Color outline;
  final Color outlineVariant;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color primary;
  final Color onPrimary;
  final Color error;
  final Color onError;
  final Color errorContainer;

  static const dark = ScColors(
    canvas: Color(0xFF131315),
    surfaceLowest: Color(0xFF0E0E10),
    surfaceLow: Color(0xFF1B1B1D),
    surface: Color(0xFF201F21),
    surfaceHigh: Color(0xFF2A2A2C),
    surfaceHighest: Color(0xFF353437),
    outline: Color(0xFF8E9192),
    outlineVariant: Color(0xFF444748),
    onSurface: Color(0xFFE5E1E4),
    onSurfaceVariant: Color(0xFFC4C7C8),
    primary: Color(0xFFFFFFFF),
    onPrimary: Color(0xFF2F3131),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
  );

  static const light = ScColors(
    canvas: Color(0xFFF9F9F7),
    surfaceLowest: Color(0xFFFFFFFF),
    surfaceLow: Color(0xFFF4F4F2),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFE8E8E6),
    surfaceHighest: Color(0xFFE2E3E1),
    outline: Color(0xFF77767B),
    outlineVariant: Color(0xFFC8C5CB),
    onSurface: Color(0xFF1A1C1B),
    onSurfaceVariant: Color(0xFF47464B),
    primary: Color(0xFF000000),
    onPrimary: Color(0xFFFFFFFF),
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
  );

  @override
  ScColors copyWith({
    Color? canvas,
    Color? surfaceLowest,
    Color? surfaceLow,
    Color? surface,
    Color? surfaceHigh,
    Color? surfaceHighest,
    Color? outline,
    Color? outlineVariant,
    Color? onSurface,
    Color? onSurfaceVariant,
    Color? primary,
    Color? onPrimary,
    Color? error,
    Color? onError,
    Color? errorContainer,
  }) {
    return ScColors(
      canvas: canvas ?? this.canvas,
      surfaceLowest: surfaceLowest ?? this.surfaceLowest,
      surfaceLow: surfaceLow ?? this.surfaceLow,
      surface: surface ?? this.surface,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      surfaceHighest: surfaceHighest ?? this.surfaceHighest,
      outline: outline ?? this.outline,
      outlineVariant: outlineVariant ?? this.outlineVariant,
      onSurface: onSurface ?? this.onSurface,
      onSurfaceVariant: onSurfaceVariant ?? this.onSurfaceVariant,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      error: error ?? this.error,
      onError: onError ?? this.onError,
      errorContainer: errorContainer ?? this.errorContainer,
    );
  }

  @override
  ScColors lerp(ThemeExtension<ScColors>? other, double t) {
    if (other is! ScColors) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return ScColors(
      canvas: mix(canvas, other.canvas),
      surfaceLowest: mix(surfaceLowest, other.surfaceLowest),
      surfaceLow: mix(surfaceLow, other.surfaceLow),
      surface: mix(surface, other.surface),
      surfaceHigh: mix(surfaceHigh, other.surfaceHigh),
      surfaceHighest: mix(surfaceHighest, other.surfaceHighest),
      outline: mix(outline, other.outline),
      outlineVariant: mix(outlineVariant, other.outlineVariant),
      onSurface: mix(onSurface, other.onSurface),
      onSurfaceVariant: mix(onSurfaceVariant, other.onSurfaceVariant),
      primary: mix(primary, other.primary),
      onPrimary: mix(onPrimary, other.onPrimary),
      error: mix(error, other.error),
      onError: mix(onError, other.onError),
      errorContainer: mix(errorContainer, other.errorContainer),
    );
  }
}

/// Convenience accessor for the active palette.
extension ScColorsContext on BuildContext {
  ScColors get scColors => Theme.of(this).extension<ScColors>()!;
}
