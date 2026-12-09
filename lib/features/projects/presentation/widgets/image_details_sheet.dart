import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/glass/glass_sheet.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/relative_time.dart';
import '../../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../../../core/widgets/media/sc_remote_image.dart';
import '../../application/project_providers.dart';
import '../../data/project_failures.dart';
import '../../domain/project_image.dart';
import '../../domain/project_preferences.dart';
import 'project_confirmations.dart';
import 'project_menu.dart';

Future<void> showImageDetailsSheet({
  required BuildContext context,
  required ProjectImage image,
}) {
  return showScGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => _ImageDetailsSheet(initialImage: image),
  );
}

class _ImageDetailsSheet extends ConsumerStatefulWidget {
  const _ImageDetailsSheet({required this.initialImage});

  final ProjectImage initialImage;

  @override
  ConsumerState<_ImageDetailsSheet> createState() => _ImageDetailsSheetState();
}

class _ImageDetailsSheetState extends ConsumerState<_ImageDetailsSheet> {
  late ProjectImage _image = widget.initialImage;
  bool _changingCategory = false;

  Future<void> _changeCategory() async {
    if (_changingCategory) return;
    final category = await showScGlassSheet<ReferenceCategory>(
      context: context,
      builder: (sheetContext) => _CategoryPicker(selected: _image.category),
    );
    if (category == null || !mounted) return;
    setState(() => _changingCategory = true);
    try {
      final updated = await ref
          .read(projectActionsProvider)
          .updateImageCategory(image: _image, category: category);
      if (mounted) setState(() => _image = updated);
    } catch (error) {
      if (mounted) {
        showProjectMessage(context, projectErrorMessage(error), error: true);
      }
    } finally {
      if (mounted) setState(() => _changingCategory = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showProjectConfirmation(
      context: context,
      title: 'Delete image?',
      message:
          'This image will be removed from your gallery and its project. '
          'This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
      action: () => ref.read(projectActionsProvider).deleteImage(_image),
    );
    if (!confirmed || !mounted) return;
    showProjectMessage(context, 'Image deleted.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final image = _image;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  image.originalName.trim().isEmpty
                      ? image.typeLabel
                      : image.originalName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.surfaceHigh,
                  borderRadius: AppRadii.pill,
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  image.kind.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ScImageFrame(
            aspectRatio: 4 / 3,
            borderRadius: AppRadii.allMd,
            child: ScStorageImage(
              storagePath: image.storagePath,
              cacheWidth: 1400,
              fit: BoxFit.contain,
              iconSize: 34,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _InfoRow(label: 'Type', value: image.typeLabel),
          _InfoRow(label: 'Project', value: image.projectDisplayTitle),
          if (image.isReference)
            _InfoRow(
              label: 'Category',
              value: image.category?.label ?? ReferenceCategory.other.label,
            ),
          _InfoRow(label: 'Size', value: formatFileSize(image.sizeBytes)),
          _InfoRow(label: 'Dimensions', value: image.resolutionLabel),
          _InfoRow(
            label: 'Added',
            value: image.createdAt == null
                ? 'Unknown'
                : formatLongDate(image.createdAt!),
          ),
          const SizedBox(height: AppSpacing.md),
          ScPrimaryButton(
            label: image.isArchivedProject
                ? 'Open archived project'
                : 'Open project',
            icon: Icons.open_in_new,
            onPressed: () {
              final router = GoRouter.of(context);
              Navigator.of(context).pop();
              router.push('/projects/${image.projectId}');
            },
          ),
          if (image.isReference) ...[
            const SizedBox(height: 8),
            ScSecondaryButton(
              label: _changingCategory ? 'Updating…' : 'Change category',
              icon: Icons.category_outlined,
              onPressed: _changingCategory ? null : _changeCategory,
            ),
          ],
          const SizedBox(height: 8),
          ScSecondaryButton(
            label: 'Delete image',
            icon: Icons.delete_outline,
            foregroundColor: colors.error,
            onPressed: _delete,
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({required this.selected});

  final ReferenceCategory? selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Text(
            'Image category',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (final category in ReferenceCategory.values)
          Semantics(
            button: true,
            selected: category == selected,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => Navigator.of(context).pop(category),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          category.label,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                      if (category == selected)
                        Icon(Icons.check, size: 20, color: colors.onSurface),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
