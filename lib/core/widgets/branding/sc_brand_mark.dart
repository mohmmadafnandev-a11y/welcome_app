import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

/// The StillCraft frame mark used on onboarding, the splash screen and the app
/// header. The asset is a transparent white PNG, tinted to the current
/// `onSurface` colour so it adapts to the light and dark palettes.
class ScBrandMark extends StatelessWidget {
  const ScBrandMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      width: size + 12,
      height: size,
      padding: EdgeInsets.all(size * 0.16),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Image.asset(
        'assets/brand/mark_white_1024.png',
        cacheWidth: (size * 3).round(),
        fit: BoxFit.contain,
        color: colors.onSurface,
        colorBlendMode: BlendMode.srcIn,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      ),
    );
  }
}
