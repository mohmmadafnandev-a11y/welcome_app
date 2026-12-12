import 'package:flutter/material.dart';

import '../theme/app_radii.dart';
import 'sc_motion.dart';

/// A tap surface with a native-feeling press scale and standard ink ripple.
///
/// The scale is intentionally tiny (1.5%) so cards feel responsive without
/// looking bouncy. Reduce-motion removes the scale but keeps the ripple.
class ScPressable extends StatefulWidget {
  const ScPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius = AppRadii.allMd,
    this.customBorder,
    this.pressedScale = 0.985,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius borderRadius;
  final ShapeBorder? customBorder;
  final double pressedScale;

  @override
  State<ScPressable> createState() => _ScPressableState();
}

class _ScPressableState extends State<ScPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final scale = !enabled || ScMotion.reduceMotion(context)
        ? 1.0
        : (_pressed ? widget.pressedScale : 1.0);

    return AnimatedScale(
      scale: scale,
      duration: ScMotion.fast,
      curve: ScMotion.emphasized,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          borderRadius: widget.customBorder == null
              ? widget.borderRadius
              : null,
          customBorder: widget.customBorder,
          onHighlightChanged: enabled ? _setPressed : null,
          child: widget.child,
        ),
      ),
    );
  }
}
