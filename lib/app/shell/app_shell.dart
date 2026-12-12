import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/glass/glass_nav_bar.dart';
import '../../core/motion/sc_motion.dart';

/// Keeps each tab alive and floats the glass navigation above the content.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: _BranchFade(
        index: navigationShell.currentIndex,
        child: navigationShell,
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SafeArea(
          top: false,
          child: GlassNavBar(
            currentIndex: navigationShell.currentIndex,
            onDestinationSelected: (index) {
              navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A short fade and lift when the selected tab changes.
///
/// The branch tree itself is not rebuilt or duplicated: only the opacity and
/// offset of the existing [navigationShell] animate, so tab state stays alive.
class _BranchFade extends StatefulWidget {
  const _BranchFade({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_BranchFade> createState() => _BranchFadeState();
}

class _BranchFadeState extends State<_BranchFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ScMotion.standard,
    value: 1,
  );

  @override
  void didUpdateWidget(covariant _BranchFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ScMotion.reduceMotion(context)) return widget.child;
    final curved = CurvedAnimation(parent: _controller, curve: ScMotion.enter);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.008),
          end: Offset.zero,
        ).animate(curved),
        child: widget.child,
      ),
    );
  }
}
