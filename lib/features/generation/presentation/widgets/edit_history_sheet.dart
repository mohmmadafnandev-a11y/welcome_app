import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/glass/glass_sheet.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/relative_time.dart';
import '../../../../core/widgets/media/sc_remote_image.dart';
import '../../../../core/widgets/states/sc_empty_state.dart';
import '../../../../core/widgets/states/sc_error_state.dart';
import '../../../../core/widgets/states/sc_loading_skeleton.dart';
import '../../../projects/application/project_providers.dart';
import '../../application/generation_providers.dart';
import '../../domain/generation_job.dart';

Future<void> showEditHistorySheet({
  required BuildContext context,
  required String projectId,
}) {
  return showScGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _EditHistorySheet(projectId: projectId),
  );
}

class _EditHistorySheet extends ConsumerWidget {
  const _EditHistorySheet({required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(editHistoryProvider(projectId));
    final colors = context.scColors;
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.68,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Editing history', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Original images are never overwritten. Every completed edit is '
            'kept as its own image.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Flexible(
            child: history.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: ScLoadingSkeleton(rows: 3, rowHeight: 84),
              ),
              error: (error, stackTrace) => ScErrorState(
                title: 'Editing history could not load',
                message: 'Check your connection and try again.',
                onRetry: () => ref.invalidate(editHistoryProvider(projectId)),
              ),
              data: (edits) {
                if (edits.isEmpty) {
                  return const ScEmptyState(
                    compact: true,
                    icon: Icons.history,
                    title: 'No edits yet',
                    message:
                        'Open a generated thumbnail and choose Edit to create '
                        'your first variation.',
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: edits.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) => _EditRow(edit: edits[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EditRow extends ConsumerWidget {
  const _EditRow({required this.edit});

  final ImageEdit edit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final thumbId = edit.resultImageId ?? edit.parentImageId;
    final thumb = ref.watch(projectImageProvider(thumbId)).value;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceLow,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 64,
              height: 64,
              child: thumb == null
                  ? ColoredBox(
                      color: colors.surfaceHigh,
                      child: Icon(
                        Icons.image_outlined,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  : ScStorageImage(
                      storagePath: thumb.storagePath,
                      cacheWidth: 160,
                      iconSize: 18,
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  edit.instruction,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  '${edit.status == 'completed' ? 'Completed' : 'Failed'} · '
                  '${relativeTime(edit.createdAt)}'
                  '${edit.isKept ? ' · kept' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: edit.status == 'completed'
                        ? colors.onSurfaceVariant
                        : colors.error,
                  ),
                ),
                if (edit.mode == 'region')
                  Text(
                    'Selection saved for a mask-capable provider',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    TextButton(
                      onPressed: () => _open(context, edit.parentImageId),
                      child: const Text('Open original'),
                    ),
                    if (edit.resultImageId != null)
                      TextButton(
                        onPressed: () => _open(context, edit.resultImageId!),
                        child: const Text('Open result'),
                      ),
                    if (edit.status != 'completed')
                      TextButton(
                        onPressed: () =>
                            _open(context, edit.parentImageId, edit: true),
                        child: const Text('Try again'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Open image',
            onPressed: () => _open(context, thumbId),
            icon: const Icon(Icons.open_in_new, size: 18),
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, String imageId, {bool edit = false}) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push(edit ? '/images/$imageId/edit' : '/images/$imageId');
  }
}
