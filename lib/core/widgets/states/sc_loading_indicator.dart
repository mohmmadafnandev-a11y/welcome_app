import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

/// Small inline progress row with a label, for button-adjacent work.
class ScInlineLoader extends StatelessWidget {
  const ScInlineLoader({super.key, this.label, this.size = 16});

  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final indicator = SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: 1.8,
        color: colors.onSurfaceVariant,
      ),
    );
    if (label == null) {
      return Semantics(label: 'Loading', child: indicator);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(label: 'Loading $label', child: indicator),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            label!,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

/// Full-area loading for screens that genuinely cannot show content yet.
///
/// Prefer skeletons for lists and grids. Use this only when the whole screen
/// is a single object (viewer, editor) and there is no meaningful layout to
/// preview.
class ScLoadingView extends StatelessWidget {
  const ScLoadingView({super.key, this.label = 'Loading', this.onDark = false});

  final String label;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final foreground = onDark ? Colors.white : colors.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: foreground),
            ),
          ],
        ),
      ),
    );
  }
}

/// A framed 16:9 skeleton used while a single image resolves.
class ScImageSkeleton extends StatelessWidget {
  const ScImageSkeleton({
    super.key,
    this.aspectRatio = 16 / 9,
    this.borderRadius = AppRadii.allMd,
    this.onDark = false,
  });

  final double aspectRatio;
  final BorderRadius borderRadius;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: onDark
              ? Colors.white.withValues(alpha: 0.06)
              : colors.surfaceHigh,
          borderRadius: borderRadius,
          border: Border.all(
            color: onDark
                ? Colors.white.withValues(alpha: 0.08)
                : colors.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        child: Center(
          child: Icon(
            Icons.image_outlined,
            size: 28,
            color: onDark
                ? Colors.white.withValues(alpha: 0.35)
                : colors.onSurfaceVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
    );
  }
}
