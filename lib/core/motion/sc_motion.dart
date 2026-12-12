import 'package:flutter/material.dart';

/// Shared motion tokens for StillCraft.
///
/// Every animation in the app should use one of these durations and curves so
/// navigation, sheets and content swaps feel like one product. Motion is
/// suppressed when the platform asks for reduced motion.
abstract final class ScMotion {
  /// Small state changes: pressed cards, selection tints.
  static const Duration fast = Duration(milliseconds: 140);

  /// Standard transitions: page pushes, content swaps, tab fades.
  static const Duration standard = Duration(milliseconds: 240);

  /// Deliberate transitions: full-screen editors and dialogs.
  static const Duration slow = Duration(milliseconds: 320);

  /// Reverse of [standard], slightly quicker so back navigation feels direct.
  static const Duration reverse = Duration(milliseconds: 200);

  /// Motion for large surfaces entering a screen.
  static const Curve enter = Curves.easeOutCubic;

  /// Motion for surfaces leaving a screen.
  static const Curve exit = Curves.easeInCubic;

  /// Motion for value or selection changes.
  static const Curve emphasized = Curves.easeOutCubic;

  /// True when the platform asks to reduce or remove motion.
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  /// Returns [duration] unless reduced motion is requested.
  static Duration resolve(BuildContext context, Duration duration) {
    return reduceMotion(context) ? Duration.zero : duration;
  }
}
