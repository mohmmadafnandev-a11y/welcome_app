import 'package:flutter/material.dart';

import '../../../core/motion/sc_motion.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/branding/sc_brand_mark.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final reduced = ScMotion.reduceMotion(context);

    return Scaffold(
      body: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: reduced ? Duration.zero : ScMotion.slow,
          curve: ScMotion.enter,
          builder: (context, value, child) {
            return Opacity(
              opacity: value,
              child: Transform.translate(
                offset: Offset(0, (1 - value) * 8),
                child: child,
              ),
            );
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ScBrandMark(size: 56),
              const SizedBox(height: 20),
              Text('StillCraft', style: theme.textTheme.headlineLarge),
              const SizedBox(height: 6),
              Text(
                'Preparing your studio',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 28),
              Semantics(
                label: 'Starting StillCraft',
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
