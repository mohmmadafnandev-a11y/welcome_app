import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../motion/sc_motion.dart';

class ScPrimaryButton extends StatelessWidget {
  const ScPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expand = true,
    this.height = 52,
    this.backgroundColor,
    this.foregroundColor,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final double height;
  final Color? backgroundColor;
  final Color? foregroundColor;

  /// Shows a small progress indicator and blocks taps while the action runs.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final textTheme = Theme.of(context).textTheme;
    final background = backgroundColor ?? colors.primary;
    final foreground = foregroundColor ?? colors.onPrimary;

    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          )
        else if (icon != null) ...[
          Icon(icon, size: 20),
          const SizedBox(width: 8),
        ],
        if (loading) const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: textTheme.labelLarge?.copyWith(fontSize: 16),
          ),
        ),
      ],
    );

    return SizedBox(
      height: height,
      width: expand ? double.infinity : null,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: loading ? background : colors.surfaceHighest,
          disabledForegroundColor: loading
              ? foreground
              : colors.onSurfaceVariant,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.allMd),
          textStyle: textTheme.labelLarge,
        ),
        child: AnimatedSwitcher(
          duration: ScMotion.resolve(context, ScMotion.fast),
          child: KeyedSubtree(key: ValueKey(loading), child: child),
        ),
      ),
    );
  }
}
