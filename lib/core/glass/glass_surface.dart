import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_colors.dart';
import 'glass_config.dart';
import 'glass_tokens.dart';

/// Reusable Liquid Glass primitive.
///
/// One blurred layer, a translucent tint, a top-edge specular highlight and a
/// hairline border. The subtree is isolated in a [RepaintBoundary] so glass
/// repaints never cascade into scroll content. When [GlassQuality.off] is
/// active the widget renders an opaque surface with the same layout.
///
/// High-contrast mode always resolves to the opaque surface so text stays
/// readable when the system asks for stronger contrast.
class GlassSurface extends ConsumerWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.padding = EdgeInsets.zero,
    this.quality,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final GlassQuality? quality;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final highContrast = MediaQuery.of(context).highContrast;
    final GlassQuality resolvedQuality = highContrast
        ? GlassQuality.off
        : (quality ?? ref.watch(glassQualityProvider));
    final colors = context.scColors;

    if (resolvedQuality == GlassQuality.off) {
      return RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceHigh,
            borderRadius: borderRadius,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Padding(padding: padding, child: child),
        ),
      );
    }

    final sigma = GlassStyles.blurSigma(resolvedQuality);
    final tint = GlassStyles.tint(colors, resolvedQuality);
    final tintSecondary = GlassStyles.tintSecondary(colors, resolvedQuality);
    final highlight = GlassStyles.highlight(colors);
    final border = GlassStyles.border(colors);

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              border: Border.all(color: border, width: 1),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [highlight, tint, tintSecondary],
                stops: const [0.0, 0.35, 1.0],
              ),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}
