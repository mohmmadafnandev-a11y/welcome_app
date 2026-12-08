import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

/// Static skeleton blocks. Intentionally not animated in Part 1: no continuous
/// decorative motion, and the layout is stable while content loads.
class ScLoadingSkeleton extends StatelessWidget {
  const ScLoadingSkeleton({super.key, this.rows = 3, this.rowHeight = 72});

  final int rows;
  final double rowHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows; i++) ...[
          Container(
            height: rowHeight,
            decoration: BoxDecoration(
              color: colors.surfaceLow,
              borderRadius: AppRadii.allMd,
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.35),
              ),
            ),
          ),
          if (i != rows - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}
