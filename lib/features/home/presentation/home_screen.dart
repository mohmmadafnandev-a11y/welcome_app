import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/branding/sc_brand_mark.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/layout/responsive.dart';
import '../../../core/widgets/layout/sc_sliver_page.dart';
import '../../../core/widgets/media/sc_project_card.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../../core/widgets/surfaces/sc_section_header.dart';
import '../../auth/application/auth_flow.dart';
import '../../projects/application/project_providers.dart';
import '../../projects/data/project_failures.dart';
import '../../projects/domain/project.dart';
import '../../projects/presentation/widgets/project_grid.dart';
import '../../projects/presentation/widgets/project_menu.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(activeProjectsProvider);
    final theme = Theme.of(context);
    final colors = context.scColors;
    final flow = ref.watch(authFlowProvider);
    final displayName = flow.profile?.fullName ?? flow.user?.displayName ?? '';
    final initials = flow.profile?.initials ?? flow.user?.initials ?? '?';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          ScSliverPage(
            onRefresh: () async {
              ref.invalidate(activeProjectsProvider);
              try {
                await ref.read(activeProjectsProvider.future);
              } catch (_) {
                // The error state is rendered from the provider.
              }
            },
            slivers: [
              SliverToBoxAdapter(
                child: Row(
                  children: [
                    const ScBrandMark(size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'StillCraft',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => context.push('/archive'),
                      tooltip: 'Archive',
                      icon: Icon(
                        Icons.inventory_2_outlined,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Semantics(
                      button: true,
                      label: displayName.isEmpty
                          ? 'Account'
                          : 'Account: $displayName',
                      child: InkWell(
                        onTap: () => context.push('/profile'),
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.surfaceHigh,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.outlineVariant.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                          child: Text(
                            initials,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
              SliverToBoxAdapter(
                child: ScSectionHeader(
                  title: 'Recent projects',
                  trailing: projects.maybeWhen(
                    data: (items) =>
                        items.isEmpty ? null : Text(_countLabel(items)),
                    orElse: () => null,
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 14)),
              ...projects.when(
                loading: () => [_skeletonGrid(context)],
                error: (error, stackTrace) => [
                  SliverToBoxAdapter(
                    child: ScErrorState(
                      title: 'Projects could not load',
                      message: projectErrorMessage(error),
                      onRetry: () => ref.invalidate(activeProjectsProvider),
                    ),
                  ),
                ],
                data: (items) => items.isEmpty
                    ? [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 24),
                            child: ScEmptyState(
                              icon: Icons.crop_16_9_rounded,
                              title: 'No projects yet',
                              message:
                                  'Create your first thumbnail to get started.',
                              action: SizedBox(
                                width: 260,
                                child: ScPrimaryButton(
                                  label: 'Create thumbnail',
                                  icon: Icons.add,
                                  onPressed: () =>
                                      context.push('/projects/new'),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ]
                    : [_projectGrid(context, ref, items)],
              ),
            ],
          ),
          Positioned(
            right: context.scIsTablet ? 48 : 24,
            bottom: MediaQuery.viewPaddingOf(context).bottom + 92,
            child: _CreateFab(onPressed: () => context.push('/projects/new')),
          ),
        ],
      ),
    );
  }

  static String _countLabel(List<Project> projects) {
    final drafts = projects.where((project) => project.isDraft).length;
    if (drafts == projects.length) {
      return drafts == 1 ? '1 draft' : '$drafts drafts';
    }
    return projects.length == 1 ? '1 project' : '${projects.length} projects';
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
            childCount: 6,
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
              key: ValueKey(project.id),
              project: project,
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

class _CreateFab extends StatelessWidget {
  const _CreateFab({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Tooltip(
      message: 'Create thumbnail',
      child: Semantics(
        button: true,
        label: 'Create thumbnail',
        child: Material(
          color: colors.primary,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onPressed();
            },
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 56,
              height: 56,
              child: Icon(Icons.add, size: 26, color: colors.onPrimary),
            ),
          ),
        ),
      ),
    );
  }
}
