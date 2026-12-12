import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

/// Static skeleton blocks. Intentionally not animated: no continuous
/// decorative motion, and the layout is stable while content loads.
class ScLoadingSkeleton extends StatelessWidget {
  const ScLoadingSkeleton({
    super.key,
    this.rows = 3,
    this.rowHeight = 72,
    this.padding = EdgeInsets.zero,
  });

  final int rows;
  final double rowHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows; i++) ...[
            ScSkeletonBlock(height: rowHeight, borderRadius: AppRadii.allMd),
            if (i != rows - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

/// A single skeleton surface with the shared bone colour and hairline border.
class ScSkeletonBlock extends StatelessWidget {
  const ScSkeletonBlock({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = AppRadii.allMd,
    this.showBorder = true,
  });

  final double? width;
  final double height;
  final BorderRadius borderRadius;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: borderRadius,
        border: showBorder
            ? Border.all(color: colors.outlineVariant.withValues(alpha: 0.25))
            : null,
      ),
    );
  }
}

/// Short skeleton line used inside card-shaped placeholders.
class ScSkeletonLine extends StatelessWidget {
  const ScSkeletonLine({
    super.key,
    required this.widthFactor,
    this.height = 10,
  });

  final double widthFactor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: colors.surfaceHigh,
          borderRadius: BorderRadius.circular(height / 2),
        ),
      ),
    );
  }
}
