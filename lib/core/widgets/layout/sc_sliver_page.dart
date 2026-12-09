import 'package:flutter/material.dart';

import '../../layout/breakpoints.dart';
import '../../theme/app_spacing.dart';

/// Width-constrained, safe-area page for sliver layouts (grids and headers).
///
/// Applies the same gutters and nav clearance as [ScResponsivePage], but keeps
/// lazy sliver grids instead of building every child inside a ListView.
class ScSliverPage extends StatelessWidget {
  const ScSliverPage({
    super.key,
    required this.slivers,
    this.onRefresh,
    this.topPadding = 16,
    this.controller,
  });

  final List<Widget> slivers;
  final Future<void> Function()? onRefresh;
  final double topPadding;
  final ScrollController? controller;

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
              ? 1080.0
              : 760.0;
          final contentWidth = constraints.maxWidth < maxWidth
              ? constraints.maxWidth
              : maxWidth;

          final scrollView = CustomScrollView(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  topPadding,
                  horizontal,
                  0,
                ),
                sliver: SliverMainAxisGroup(slivers: slivers),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.navClearance),
              ),
            ],
          );

          return Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: contentWidth,
              child: onRefresh == null
                  ? scrollView
                  : RefreshIndicator(
                      onRefresh: onRefresh!,
                      edgeOffset: 12,
                      child: scrollView,
                    ),
            ),
          );
        },
      ),
    );
  }
}
