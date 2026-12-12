import 'package:flutter/material.dart';

import '../../layout/breakpoints.dart';
import '../../theme/app_spacing.dart';

/// Safe, scrollable, width-constrained page body used by the shell screens.
class ScResponsivePage extends StatelessWidget {
  const ScResponsivePage({
    super.key,
    required this.children,
    this.controller,
    this.topPadding = 20,
  });

  final List<Widget> children;
  final ScrollController? controller;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = constraints.maxWidth >= Breakpoints.large
              ? 48.0
              : 24.0;
          final maxWidth = constraints.maxWidth >= Breakpoints.large
              ? 920.0
              : 760.0;
          final contentWidth = constraints.maxWidth < maxWidth
              ? constraints.maxWidth
              : maxWidth;

          return Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: contentWidth,
              child: ListView(
                controller: controller,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  topPadding,
                  horizontal,
                  AppSpacing.navClearance,
                ),
                children: children,
              ),
            ),
          );
        },
      ),
    );
  }
}
