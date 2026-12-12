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
import '../../../core/widgets/states/sc_loading_skeleton.dart';
import '../../../core/widgets/surfaces/sc_section_header.dart';
import '../../auth/application/auth_flow.dart';
import '../../billing/application/billing_providers.dart';
import '../../generation/application/generation_providers.dart';
import '../../generation/data/generation_failures.dart';
import '../../generation/domain/generation_job.dart';
import '../../generation/presentation/widgets/generation_status_card.dart';
import '../../projects/application/project_providers.dart';
import '../../projects/data/project_failures.dart';
import '../../projects/domain/project.dart';
import '../../projects/presentation/widgets/project_grid.dart';
import '../../projects/presentation/widgets/project_menu.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(generationActionsProvider).recoverActiveJobs();
    });
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(activeProjectsProvider);
    final recentJobs =
        ref.watch(recentJobsProvider).value ?? const <GenerationJob>[];
    final visibleJobs = recentJobs
        .where(
          (job) =>
              job.isActive ||
              job.status == GenerationJobStatus.failed ||
              job.status == GenerationJobStatus.partiallyCompleted,
        )
        .take(2)
        .toList(growable: false);
    final theme = Theme.of(context);
    final colors = context.scColors;
    final flow = ref.watch(authFlowProvider);
    final displayName = flow.profile?.fullName ?? flow.user?.displayName ?? '';
    final initials = flow.profile?.initials ?? flow.user?.initials ?? '?';
    final billing = ref.watch(billingSummaryProvider);
    final balance = billing.value?.account.balance;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          ScSliverPage(
            onRefresh: () async {
              ref.invalidate(activeProjectsProvider);
              ref.invalidate(recentJobsProvider);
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
                    if (balance != null) ...[
                      _CreditChip(
                        balance: balance,
                        onTap: () => context.push('/billing'),
                      ),
                      const SizedBox(width: 4),
                    ] else if (billing.isLoading) ...[
                      const ScSkeletonBlock(
                        width: 58,
                        height: 32,
                        borderRadius: BorderRadius.all(Radius.circular(999)),
                        showBorder: false,
                      ),
                      const SizedBox(width: 4),
                    ],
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
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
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
                      ),
                    ),
                  ],
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
              if (visibleJobs.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: ScSectionHeader(
                    title: 'Generation',
                    trailing: Text(
                      visibleJobs.any((job) => job.isActive)
                          ? 'In progress'
                          : 'Needs attention',
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 12)),
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      for (final job in visibleJobs)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: GenerationStatusCard(
                            job: job,
                            onOpen: () =>
                                context.push('/projects/${job.projectId}'),
                            onRetry: job.canRetry ? () => _retry(job) : null,
                            onCancel: job.isActive ? () => _cancel(job) : null,
                            onResume: job.isActive ? () => _resume(job) : null,
                          ),
                        ),
                    ],
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 18)),
              ],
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

  Future<void> _retry(GenerationJob job) async {
    try {
      await ref.read(generationActionsProvider).retryJob(job);
      if (mounted) showProjectMessage(context, 'Retrying failed variations.');
    } catch (error) {
      if (mounted) {
        showProjectMessage(context, generationErrorMessage(error), error: true);
      }
    }
  }

  Future<void> _cancel(GenerationJob job) async {
    try {
      await ref.read(generationActionsProvider).cancelJob(job);
      if (mounted) showProjectMessage(context, 'Generation cancelled.');
    } catch (error) {
      if (mounted) {
        showProjectMessage(context, generationErrorMessage(error), error: true);
      }
    }
  }

  Future<void> _resume(GenerationJob job) async {
    try {
      await ref.read(generationActionsProvider).resume(job);
      if (mounted) showProjectMessage(context, 'Resuming generation.');
    } catch (error) {
      if (mounted) {
        showProjectMessage(context, generationErrorMessage(error), error: true);
      }
    }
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

/// Compact, honest balance shortcut. Hidden until the server reports a balance
/// so the top bar never shows a guessed number.
class _CreditChip extends StatelessWidget {
  const _CreditChip({required this.balance, required this.onTap});

  final int balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '$balance credits. Open plan and credits.',
      child: Material(
        color: colors.surfaceHigh,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.toll_outlined,
                      size: 16,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '$balance',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
