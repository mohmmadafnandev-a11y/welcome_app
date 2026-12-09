import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../../core/widgets/layout/sc_top_bar.dart';
import '../../../core/widgets/media/sc_remote_image.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../../core/widgets/states/sc_loading_skeleton.dart';
import '../application/project_providers.dart';
import '../data/project_failures.dart';
import '../domain/project.dart';
import '../domain/project_details.dart';
import '../domain/project_image.dart';
import '../presentation/widgets/image_details_sheet.dart';
import 'widgets/duplicate_project_dialog.dart';
import 'widgets/project_confirmations.dart';
import 'widgets/project_menu.dart';

class ProjectDetailsScreen extends ConsumerWidget {
  const ProjectDetailsScreen({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(projectDetailsProvider(projectId));

    return details.when(
      loading: () => const _DetailsFrame(
        title: 'Project',
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: ScLoadingSkeleton(rows: 5, rowHeight: 84),
        ),
      ),
      error: (error, stackTrace) => _DetailsFrame(
        title: 'Project',
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ScErrorState(
            title: 'Project could not load',
            message: projectErrorMessage(error),
            onRetry: () => ref.invalidate(projectDetailsProvider(projectId)),
          ),
        ),
      ),
      data: (value) {
        if (value == null) {
          return _DetailsFrame(
            title: 'Project',
            child: ScEmptyState(
              icon: Icons.search_off,
              title: 'Project not found',
              message: 'It may have been deleted from another session.',
              action: ScSecondaryButton(
                label: 'Back to projects',
                expand: false,
                onPressed: () => context.go('/home'),
              ),
            ),
          );
        }
        return _DetailsBody(details: value);
      },
    );
  }
}

class _DetailsFrame extends StatelessWidget {
  const _DetailsFrame({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScTopBar(title: title),
            Expanded(child: SingleChildScrollView(child: child)),
          ],
        ),
      ),
    );
  }
}

class _DetailsBody extends ConsumerWidget {
  const _DetailsBody({required this.details});

  final ProjectDetails details;

  Project get project => details.project;

  Future<void> _duplicate(BuildContext context, WidgetRef ref) async {
    final copy = await showDuplicateProjectDialog(
      context: context,
      project: project,
    );
    if (copy == null || !context.mounted) return;
    showProjectMessage(context, 'Project duplicated.');
    context.push('/projects/${copy.id}');
  }

  Future<void> _archive(BuildContext context, WidgetRef ref) async {
    final confirmed = await showProjectConfirmation(
      context: context,
      title: 'Move to archive?',
      message: 'You can restore this project later.',
      confirmLabel: 'Archive',
      action: () => ref.read(projectActionsProvider).archiveProject(project.id),
    );
    if (!confirmed || !context.mounted) return;
    showProjectMessage(context, 'Project archived.');
    context.pop();
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(projectActionsProvider).unarchiveProject(project.id);
      if (context.mounted) showProjectMessage(context, 'Project restored.');
    } catch (error) {
      if (context.mounted) {
        showProjectMessage(context, projectErrorMessage(error), error: true);
      }
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showProjectConfirmation(
      context: context,
      title: 'Delete project?',
      message:
          'This project and its reference images will be permanently deleted. '
          'This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
      action: () => ref.read(projectActionsProvider).deleteProject(project.id),
    );
    if (!confirmed || !context.mounted) return;
    showProjectMessage(context, 'Project deleted.');
    context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final generated = details.generatedImages;
    final references = details.referenceImages;
    final previewPath = details.previewPath;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScTopBar(
              title: project.displayTitle,
              actions: [
                IconButton(
                  onPressed: () async {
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
                      popOnRemove: true,
                    );
                  },
                  tooltip: 'Project options',
                  icon: Icon(Icons.more_vert, color: colors.onSurfaceVariant),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (project.isArchived) ...[
                          _ArchivedBanner(project: project),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        if (previewPath != null)
                          ScImageFrame(
                            aspectRatio: 16 / 9,
                            borderRadius: AppRadii.allLg,
                            child: ScStorageImage(
                              storagePath: previewPath,
                              cacheWidth: 1400,
                              iconSize: 34,
                            ),
                          )
                        else
                          const _EmptyPreview(),
                        if (generated.length > 1) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 64,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: generated.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final image = generated[index];
                                return SizedBox(
                                  width: 96,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: InkWell(
                                      onTap: () => showImageDetailsSheet(
                                        context: context,
                                        image: image,
                                      ),
                                      child: ScStorageImage(
                                        storagePath: image.storagePath,
                                        cacheWidth: 240,
                                        iconSize: 20,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        if (!project.isArchived) ...[
                          ScPrimaryButton(
                            label: 'Edit project',
                            icon: Icons.edit_outlined,
                            onPressed: () =>
                                context.push('/projects/${project.id}/edit'),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ScSecondaryButton(
                                label: 'Duplicate',
                                icon: Icons.content_copy_outlined,
                                expand: false,
                                height: 44,
                                onPressed: () => _duplicate(context, ref),
                              ),
                              ScSecondaryButton(
                                label: 'Archive',
                                icon: Icons.inventory_2_outlined,
                                expand: false,
                                height: 44,
                                onPressed: () => _archive(context, ref),
                              ),
                              ScSecondaryButton(
                                label: 'Delete',
                                icon: Icons.delete_outline,
                                expand: false,
                                height: 44,
                                foregroundColor: colors.error,
                                onPressed: () => _delete(context, ref),
                              ),
                            ],
                          ),
                        ] else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ScPrimaryButton(
                                label: 'Restore project',
                                icon: Icons.unarchive_outlined,
                                expand: false,
                                height: 44,
                                onPressed: () => _restore(context, ref),
                              ),
                              ScSecondaryButton(
                                label: 'Delete permanently',
                                icon: Icons.delete_outline,
                                expand: false,
                                height: 44,
                                foregroundColor: colors.error,
                                onPressed: () => _delete(context, ref),
                              ),
                            ],
                          ),
                        const SizedBox(height: AppSpacing.xl),
                        _InformationCard(project: project),
                        const SizedBox(height: AppSpacing.lg),
                        _ReferencesCard(references: references),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Created ${formatLongDate(project.createdAt)} · '
                          'Updated ${relativeTime(project.updatedAt)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArchivedBanner extends StatelessWidget {
  const _ArchivedBanner({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceLow,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 18,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Archived ${relativeTime(project.archivedAt)}. '
              'Restore it to edit this project.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPreview extends StatelessWidget {
  const _EmptyPreview();

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep a 16:9 placeholder where it fits, but never let the truthful
        // copy clip on narrow screens or at large text scales.
        return Container(
          constraints: BoxConstraints(minHeight: constraints.maxWidth * 9 / 16),
          decoration: BoxDecoration(
            color: colors.surfaceLow,
            borderRadius: AppRadii.allLg,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.crop_16_9_rounded,
                    size: 32,
                    color: colors.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No thumbnail generated yet',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Generation will be available in a later phase.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InformationCard extends StatelessWidget {
  const _InformationCard({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Project information',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              _StatusPill(label: project.statusLabel),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _InfoBlock(
            label: 'Video title',
            value: project.videoTitle.trim().isEmpty
                ? 'Not set'
                : project.videoTitle.trim(),
          ),
          if (project.videoDescription.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            _InfoBlock(
              label: 'Video description',
              value: project.videoDescription.trim(),
            ),
          ],
          if (project.thumbnailDescription.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            _InfoBlock(
              label: 'Thumbnail description',
              value: project.thumbnailDescription.trim(),
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 20,
            runSpacing: 14,
            children: [
              _MetaItem(label: 'Style', value: project.styleLabel),
              _MetaItem(label: 'Aspect ratio', value: project.aspectRatioLabel),
              _MetaItem(label: 'Quantity', value: project.quantityLabel),
            ],
          ),
          if (project.keywords.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Keywords',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final keyword in project.keywords)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceHigh,
                      borderRadius: AppRadii.pill,
                      border: Border.all(
                        color: colors.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(keyword, style: theme.textTheme.bodySmall),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoBlock extends StatelessWidget {
  const _InfoBlock({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 3),
        Text(value, style: theme.textTheme.bodyLarge),
      ],
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 3),
          Text(value, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: AppRadii.pill,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: colors.onSurfaceVariant),
      ),
    );
  }
}

class _ReferencesCard extends StatelessWidget {
  const _ReferencesCard({required this.references});

  final List<ProjectImage> references;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Reference images',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(
                references.isEmpty ? 'None' : '${references.length}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (references.isEmpty)
            Text(
              'No reference images were added to this project.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            )
          else
            Wrap(
              spacing: 12,
              runSpacing: 14,
              children: [
                for (final image in references) _ReferenceThumb(image: image),
              ],
            ),
        ],
      ),
    );
  }
}

class _ReferenceThumb extends StatelessWidget {
  const _ReferenceThumb({required this.image});

  final ProjectImage image;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    const size = 96.0;
    return SizedBox(
      width: size,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: ClipRRect(
              borderRadius: AppRadii.allMd,
              child: InkWell(
                onTap: () =>
                    showImageDetailsSheet(context: context, image: image),
                child: ScStorageImage(
                  storagePath: image.storagePath,
                  cacheWidth: 320,
                  iconSize: 20,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            image.category?.label ?? 'Reference',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
