import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/widgets/media/sc_remote_image.dart';
import '../../../../core/widgets/states/sc_empty_state.dart';
import '../../application/pending_reference.dart';
import '../../domain/project_image.dart';

const double _tileSize = 104;

/// Grid of stored and pending reference images for the create/edit form.
class ProjectReferenceEditor extends StatelessWidget {
  const ProjectReferenceEditor({
    super.key,
    required this.existing,
    required this.removedImageIds,
    required this.pending,
    required this.onToggleExistingRemoved,
    required this.onRemovePending,
    required this.onChangePendingCategory,
    this.onRetryPending,
    this.enabled = true,
  });

  final List<ProjectImage> existing;
  final Set<String> removedImageIds;
  final List<PendingReference> pending;
  final ValueChanged<ProjectImage> onToggleExistingRemoved;
  final ValueChanged<PendingReference> onRemovePending;
  final ValueChanged<PendingReference> onChangePendingCategory;
  final ValueChanged<PendingReference>? onRetryPending;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (existing.isEmpty && pending.isEmpty) {
      return const ScEmptyState(
        compact: true,
        icon: Icons.add_photo_alternate_outlined,
        title: 'No references yet',
        message:
            'Add character, product or style images to guide generation. '
            'They stay private to your account.',
      );
    }

    return Wrap(
      spacing: 12,
      runSpacing: 14,
      children: [
        for (final image in existing)
          _ExistingTile(
            key: ValueKey('existing-${image.id}'),
            image: image,
            removed: removedImageIds.contains(image.id),
            enabled: enabled,
            onToggle: () => onToggleExistingRemoved(image),
          ),
        for (final reference in pending)
          _PendingTile(
            key: ValueKey('pending-${reference.id}'),
            reference: reference,
            enabled: enabled,
            onRemove: () => onRemovePending(reference),
            onChangeCategory: () => onChangePendingCategory(reference),
            onRetry: onRetryPending == null
                ? null
                : () => onRetryPending!(reference),
          ),
      ],
    );
  }
}

class _ExistingTile extends StatelessWidget {
  const _ExistingTile({
    super.key,
    required this.image,
    required this.removed,
    required this.enabled,
    required this.onToggle,
  });

  final ProjectImage image;
  final bool removed;
  final bool enabled;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return SizedBox(
      width: _tileSize,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _tileSize,
            height: _tileSize,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: AppRadii.allMd,
                  child: Opacity(
                    opacity: removed ? 0.35 : 1,
                    child: ScStorageImage(
                      storagePath: image.storagePath,
                      cacheWidth: 320,
                      iconSize: 22,
                    ),
                  ),
                ),
                if (removed)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceLowest.withValues(alpha: 0.9),
                        borderRadius: AppRadii.pill,
                      ),
                      child: Text(
                        'Removed',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: _RoundAction(
                    icon: removed ? Icons.undo : Icons.close,
                    tooltip: removed ? 'Undo remove' : 'Remove reference',
                    onTap: enabled ? onToggle : null,
                  ),
                ),
              ],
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

class _PendingTile extends StatelessWidget {
  const _PendingTile({
    super.key,
    required this.reference,
    required this.enabled,
    required this.onRemove,
    required this.onChangeCategory,
    this.onRetry,
  });

  final PendingReference reference;
  final bool enabled;
  final VoidCallback onRemove;
  final VoidCallback onChangeCategory;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final state = reference.state;
    final canRemove = enabled && state != ReferenceUploadState.uploading;

    return SizedBox(
      width: _tileSize,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _tileSize,
            height: _tileSize,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: AppRadii.allMd,
                  child: ColoredBox(
                    color: colors.surfaceHigh,
                    child: Image(
                      image: ResizeImage(reference.file.preview, width: 320),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        Icons.broken_image_outlined,
                        size: 22,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                if (state != ReferenceUploadState.pending)
                  _UploadOverlay(reference: reference, onRetry: onRetry),
                if (canRemove)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: _RoundAction(
                      icon: Icons.close,
                      tooltip: 'Remove reference',
                      onTap: onRemove,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: enabled && state != ReferenceUploadState.uploading
                ? onChangeCategory
                : null,
            borderRadius: BorderRadius.circular(4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    reference.category.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ),
                Icon(
                  Icons.expand_more,
                  size: 14,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UploadOverlay extends StatelessWidget {
  const _UploadOverlay({required this.reference, this.onRetry});

  final PendingReference reference;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final failed = reference.state == ReferenceUploadState.failed;
    final uploaded = reference.state == ReferenceUploadState.uploaded;

    return ClipRRect(
      borderRadius: AppRadii.allMd,
      child: ColoredBox(
        color: colors.surfaceLowest.withValues(alpha: 0.78),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: uploaded
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 20,
                        color: colors.onSurface,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Uploaded',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  )
                : failed
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.cloud_off_outlined,
                        size: 20,
                        color: colors.error,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Failed',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: colors.error),
                      ),
                      if (onRetry != null) ...[
                        const SizedBox(height: 2),
                        InkWell(
                          onTap: onRetry,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Text(
                              'Retry',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: colors.onSurface,
                                    decoration: TextDecoration.underline,
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.6,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Uploading',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.canvas.withValues(alpha: 0.8),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Icon(icon, size: 15, color: colors.onSurface),
          ),
        ),
      ),
    );
  }
}
