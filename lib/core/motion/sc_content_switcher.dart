import 'package:flutter/material.dart';

import 'sc_motion.dart';

/// Swaps between loading, error and content states with a short fade and rise.
///
/// Give each state a distinct [Key] (for example `ValueKey('content')`) so the
/// switcher animates only when the state actually changes.
class ScContentSwitcher extends StatelessWidget {
  const ScContentSwitcher({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = ScMotion.resolve(context, ScMotion.standard);
    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: ScMotion.resolve(context, ScMotion.reverse),
      switchInCurve: ScMotion.enter,
      switchOutCurve: ScMotion.exit,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          alignment: AlignmentDirectional.topCenter,
          children: [...previousChildren, ?currentChild],
        );
      },
      transitionBuilder: (child, animation) {
        if (duration == Duration.zero) return child;
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0, 0.012),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(parent: animation, curve: ScMotion.enter),
                ),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
