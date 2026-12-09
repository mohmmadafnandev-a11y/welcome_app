import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

/// The StillCraft frame mark used on onboarding and the app header.
class ScBrandMark extends StatelessWidget {
  const ScBrandMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      width: size + 12,
      height: size,
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Icon(
        Icons.crop_16_9_rounded,
        size: size * 0.5,
        color: colors.onSurface,
      ),
    );
  }
}
