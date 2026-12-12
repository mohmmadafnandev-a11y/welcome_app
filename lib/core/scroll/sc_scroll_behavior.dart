import 'package:flutter/material.dart';

/// App-wide scroll feel: iOS-style rubber banding on every platform, no glow
/// or stretch overscroll indicator, and no scrollbars on touch devices.
///
/// Keeping one behaviour means lists, grids, sheets and dialogs all respond
/// the same way, which is the main source of a "native" feel.
class ScScrollBehavior extends MaterialScrollBehavior {
  const ScScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
