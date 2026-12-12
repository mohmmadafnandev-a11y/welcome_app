import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'sc_motion.dart';

/// A restrained horizontal push used by most detail screens.
///
/// The incoming page slides a short distance and fades in while the outgoing
/// page eases back slightly. It never zooms, never overshoots and is skipped
/// entirely when reduced motion is enabled.
Page<void> scSlidePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: ScMotion.standard,
    reverseTransitionDuration: ScMotion.reverse,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (ScMotion.reduceMotion(context)) return child;

      final curved = CurvedAnimation(
        parent: animation,
        curve: ScMotion.enter,
        reverseCurve: ScMotion.exit,
      );
      final secondary = CurvedAnimation(
        parent: secondaryAnimation,
        curve: ScMotion.enter,
        reverseCurve: ScMotion.exit,
      );

      return SlideTransition(
        position: Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(-0.025, 0),
        ).animate(secondary),
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.55, end: 1).animate(curved),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.06, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

/// A quiet rise and fade used by onboarding, splash and confirmation screens.
Page<void> scFadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: ScMotion.standard,
    reverseTransitionDuration: ScMotion.reverse,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (ScMotion.reduceMotion(context)) return child;

      final curved = CurvedAnimation(
        parent: animation,
        curve: ScMotion.enter,
        reverseCurve: ScMotion.exit,
      );
      return FadeTransition(
        opacity: Tween<double>(begin: 0, end: 1).animate(curved),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.015),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// The full-screen rise used by the create and edit flows.
Page<void> scRisePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: ScMotion.standard,
    reverseTransitionDuration: ScMotion.reverse,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (ScMotion.reduceMotion(context)) return child;

      final curved = CurvedAnimation(
        parent: animation,
        curve: ScMotion.enter,
        reverseCurve: ScMotion.exit,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}
