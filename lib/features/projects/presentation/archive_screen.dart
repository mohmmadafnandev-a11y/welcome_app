import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../../core/widgets/layout/sc_sliver_page.dart';
import '../../../core/widgets/layout/sc_top_bar.dart';
import '../../../core/widgets/media/sc_project_card.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../projects/application/project_providers.dart';
import '../../projects/domain/project.dart';
import '../../projects/data/project_failures.dart';
import '../../projects/presentation/widgets/project_grid.dart';
import '../../projects/presentation/widgets/project_menu.dart';

class ArchiveScreen extends ConsumerWidget {
  const ArchiveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(archivedProjectsProvider);
    final colors = context.scColors;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScTopBar(title: 'Archive'),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: ScSliverPage(
                  onRefresh: () async {
                    ref.invalidate(archivedProjectsProvider);
                    try {
                      await ref.read(archivedProjectsProvider.future);
                    } catch (_) {
                      // The error state is rendered from the provider.
                    }
                  },
                  slivers: [
                    SliverToBoxAdapter(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              projects.maybeWhen(
                                data: (items) => items.isEmpty
                                    ? 'No archived projects'
                                    : items.length == 1
                                    ? '1 archived project'
                                    : '${items.length} archived projects',
                                orElse: () => 'Archive',
                              ),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          Text(
                            'Hold a card for options',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 14)),
                    ...projects.when(
                      loading: () => [_skeletonGrid(context)],
                      error: (error, stackTrace) => [
                        SliverToBoxAdapter(
                          child: ScErrorState(
                            title: 'Archive could not load',
                            message: projectErrorMessage(error),
                            onRetry: () =>
                                ref.invalidate(archivedProjectsProvider),
                          ),
                        ),
                      ],
                      data: (items) {
                        if (items.isEmpty) {
                          return [
                            SliverToBoxAdapter(
                              child: ScEmptyState(
                                icon: Icons.inventory_2_outlined,
                                title: 'No archived projects',
                                message:
                                    'Projects you archive will appear here and '
                                    'remain stored until you delete them.',
                                action: ScSecondaryButton(
                                  label: 'Back to projects',
                                  expand: false,
                                  onPressed: () => context.go('/home'),
                                ),
                              ),
                            ),
                          ];
                        }
                        return [_projectGrid(context, ref, items)];
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _skeletonGrid(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        return SliverGrid(
          gridDelegate: projectGridDelegate(
            context,
            constraints.crossAxisExtent,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => const ScProjectCardSkeleton(),
            childCount: 4,
          ),
        );
      },
    );
  }

  static Widget _projectGrid(
    BuildContext context,
    WidgetRef ref,
    List<Project> projects,
  ) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        return SliverGrid(
          gridDelegate: projectGridDelegate(
            context,
            constraints.crossAxisExtent,
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final project = projects[index];
            return ScProjectCard(
              project: project,
              subtitle: 'Archived ${relativeTime(project.archivedAt)}',
              onOpen: () => context.push('/projects/${project.id}'),
              onMenu: () async {
                final action = await showProjectMenuSheet(
                  context: context,
                  project: project,
                );
                if (action == null || !context.mounted) return;
                await handleProjectMenuAction(
                  context: context,
                  ref: ref,
                  project: project,
                  action: action,
                );
              },
            );
          }, childCount: projects.length),
        );
      },
    );
  }
}
