import 'package:flutter/material.dart';

import '../../motion/sc_motion.dart';
import '../../theme/app_colors.dart';

/// Square icon button with at least a 44 dp touch target, a surface container
/// and a restrained press scale. Disabled buttons never look tappable.
class ScIconButton extends StatefulWidget {
  const ScIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 44,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;

  @override
  State<ScIconButton> createState() => _ScIconButtonState();
}

class _ScIconButtonState extends State<ScIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final enabled = widget.onPressed != null;
    final scale = !enabled || ScMotion.reduceMotion(context)
        ? 1.0
        : (_pressed ? 0.94 : 1.0);

    final button = Semantics(
      button: true,
      enabled: enabled,
      label: widget.tooltip,
      child: AnimatedScale(
        scale: scale,
        duration: ScMotion.fast,
        curve: ScMotion.emphasized,
        child: Material(
          color: enabled ? colors.surfaceHigh : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: InkWell(
            onTap: widget.onPressed,
            onHighlightChanged: enabled
                ? (value) => setState(() => _pressed = value)
                : null,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: Icon(
                widget.icon,
                size: 20,
                color: enabled ? colors.onSurface : colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip == null) return button;
    return Tooltip(
      message: widget.tooltip!,
      excludeFromSemantics: true,
      child: button,
    );
  }
}
