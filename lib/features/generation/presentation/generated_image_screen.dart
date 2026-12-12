import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/glass/glass_config.dart';
import '../../../core/glass/glass_sheet.dart';
import '../../../core/glass/glass_tokens.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../../core/widgets/media/sc_remote_image.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../../core/widgets/states/sc_loading_indicator.dart';
import '../../projects/application/project_providers.dart';
import '../../projects/data/project_failures.dart';
import '../../projects/domain/project_image.dart';
import '../../projects/presentation/widgets/project_confirmations.dart';
import '../../projects/presentation/widgets/project_menu.dart';
import '../application/generation_providers.dart';
import '../application/image_export_service.dart';
import 'widgets/edit_history_sheet.dart';

class GeneratedImageScreen extends ConsumerWidget {
  const GeneratedImageScreen({super.key, required this.imageId});

  final String imageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = ref.watch(projectImageProvider(imageId));
    return image.when(
      loading: () => const Scaffold(
        backgroundColor: Colors.black,
        body: ScLoadingView(label: 'Loading thumbnail', onDark: true),
      ),
      error: (error, stackTrace) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              _ViewerTopBar(title: 'Thumbnail', onInfo: null),
              Expanded(
                child: ScErrorState(
                  title: 'Thumbnail could not load',
                  message: projectErrorMessage(error),
                  onRetry: () => ref.invalidate(projectImageProvider(imageId)),
                ),
              ),
            ],
          ),
        ),
      ),
      data: (value) {
        if (value == null) {
          return Scaffold(
            backgroundColor: Colors.black,
            body: SafeArea(
              child: Column(
                children: [
                  _ViewerTopBar(title: 'Thumbnail', onInfo: null),
                  Expanded(
                    child: ScEmptyState(
                      icon: Icons.image_not_supported_outlined,
                      title: 'Thumbnail not found',
                      message: 'It may have been deleted from another session.',
                      action: ScSecondaryButton(
                        label: 'Back to gallery',
                        expand: false,
                        onPressed: () => context.go('/gallery'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return _GeneratedImageBody(image: value);
      },
    );
  }
}

class _GeneratedImageBody extends ConsumerStatefulWidget {
  const _GeneratedImageBody({required this.image});

  final ProjectImage image;

  @override
  ConsumerState<_GeneratedImageBody> createState() =>
      _GeneratedImageBodyState();
}

class _GeneratedImageBodyState extends ConsumerState<_GeneratedImageBody> {
  bool _saving = false;
  bool _sharing = false;
  Uint8List? _bytes;

  ProjectImage get image => widget.image;

  Future<Uint8List?> _loadBytes() async {
    if (_bytes != null) return _bytes;
    try {
      final service = ref.read(imageExportServiceProvider);
      final bytes = await service.loadStorageImage(image.storagePath);
      _bytes = bytes;
      return bytes;
    } catch (error) {
      if (mounted) {
        showProjectMessage(context, exportErrorMessage(error), error: true);
      }
      return null;
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final bytes = await _loadBytes();
      if (!mounted) return;
      if (bytes == null) return;
      await ref
          .read(imageExportServiceProvider)
          .saveToGallery(
            bytes: bytes,
            fileName: fileNameForImage(
              imageId: image.id,
              mimeType: image.mimeType,
            ),
          );
      if (mounted) {
        showProjectMessage(context, 'Saved to the StillCraft album.');
      }
    } catch (error) {
      if (mounted) {
        showProjectMessage(context, exportErrorMessage(error), error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final bytes = await _loadBytes();
      if (!mounted) return;
      if (bytes == null) return;
      final box = context.findRenderObject() as RenderBox?;
      await ref
          .read(imageExportServiceProvider)
          .shareImage(
            bytes: bytes,
            fileName: fileNameForImage(
              imageId: image.id,
              mimeType: image.mimeType,
            ),
            sharePositionOrigin: box == null
                ? null
                : box.localToGlobal(Offset.zero) & box.size,
          );
    } catch (error) {
      if (mounted) {
        showProjectMessage(context, exportErrorMessage(error), error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _sharing = false);
      }
    }
  }

  Future<void> _delete() async {
    final confirmed = await showProjectConfirmation(
      context: context,
      title: 'Delete thumbnail?',
      message:
          'This generated image will be removed from the project and gallery. '
          'Editing history that points to it is also removed. This cannot be '
          'undone.',
      confirmLabel: 'Delete',
      destructive: true,
      action: () => ref.read(projectActionsProvider).deleteImage(image),
    );
    if (!confirmed || !mounted) return;
    showProjectMessage(context, 'Thumbnail deleted.');
    Navigator.of(context).pop();
  }

  void _showInfo() {
    showScGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _ImageInfoSheet(image: image),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ratio = _imageRatio(image);
    final blurSigma = GlassStyles.blurSigma(ref.watch(glassQualityProvider));
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _ViewerTopBar(
              title: image.projectDisplayTitle,
              onInfo: _showInfo,
              trailing: [
                IconButton(
                  tooltip: 'Editing history',
                  onPressed: () => showEditHistorySheet(
                    context: context,
                    projectId: image.projectId,
                  ),
                  icon: const Icon(Icons.history, color: Colors.white),
                ),
                IconButton(
                  tooltip: 'Delete',
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline, color: Colors.white),
                ),
              ],
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  var width = constraints.maxWidth;
                  var height = width / ratio;
                  if (height > constraints.maxHeight) {
                    height = constraints.maxHeight;
                    width = height * ratio;
                  }
                  return Center(
                    child: SizedBox(
                      width: width,
                      height: height,
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 5,
                        clipBehavior: Clip.none,
                        child: ScStorageImage(
                          storagePath: image.storagePath,
                          fit: BoxFit.contain,
                          cacheWidth: 1800,
                          iconSize: 40,
                          semanticLabel: image.projectDisplayTitle,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: ClipRRect(
                borderRadius: AppRadii.allLg,
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: blurSigma,
                    sigmaY: blurSigma,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.48),
                      borderRadius: AppRadii.allLg,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceEvenly,
                      runAlignment: WrapAlignment.center,
                      spacing: 4,
                      runSpacing: 8,
                      children: [
                        _ViewerAction(
                          icon: _saving
                              ? Icons.hourglass_top_outlined
                              : Icons.download_outlined,
                          label: _saving ? 'Saving' : 'Save',
                          onTap: _saving ? null : _save,
                        ),
                        _ViewerAction(
                          icon: Icons.share_outlined,
                          label: _sharing ? 'Sharing' : 'Share',
                          onTap: _sharing ? null : _share,
                        ),
                        _ViewerAction(
                          icon: Icons.brush_outlined,
                          label: 'Edit',
                          onTap: () => context.push('/images/${image.id}/edit'),
                        ),
                        _ViewerAction(
                          icon: Icons.history,
                          label: 'History',
                          onTap: () => showEditHistorySheet(
                            context: context,
                            projectId: image.projectId,
                          ),
                        ),
                        _ViewerAction(
                          icon: Icons.info_outline,
                          label: 'Info',
                          onTap: _showInfo,
                        ),
                        _ViewerAction(
                          icon: Icons.delete_outline,
                          label: 'Delete',
                          onTap: _delete,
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

  static double _imageRatio(ProjectImage image) {
    final width = image.width;
    final height = image.height;
    if (width == null || height == null || height <= 0) return 16 / 9;
    return width / height;
  }
}

class _ViewerTopBar extends StatelessWidget {
  const _ViewerTopBar({
    required this.title,
    required this.onInfo,
    this.trailing = const [],
  });

  final String title;
  final VoidCallback? onInfo;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          IconButton(
            onPressed: () => context.pop(),
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: Colors.white),
            ),
          ),
          ...trailing,
          if (onInfo != null)
            IconButton(
              onPressed: onInfo,
              tooltip: 'Image information',
              icon: const Icon(Icons.info_outline, color: Colors.white),
            ),
        ],
      ),
    );
  }
}

class _ViewerAction extends StatelessWidget {
  const _ViewerAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 60,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 22,
                color: enabled
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: enabled
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImageInfoSheet extends ConsumerWidget {
  const _ImageInfoSheet({required this.image});

  final ProjectImage image;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final output = ref.watch(outputForImageProvider(image.id)).value;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Thumbnail information', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          _InfoRow(label: 'Project', value: image.projectDisplayTitle),
          _InfoRow(label: 'Type', value: image.typeLabel),
          _InfoRow(
            label: 'Created',
            value: image.createdAt == null
                ? 'Unknown'
                : relativeTime(image.createdAt),
          ),
          _InfoRow(label: 'Dimensions', value: image.resolutionLabel),
          _InfoRow(label: 'File size', value: formatFileSize(image.sizeBytes)),
          _InfoRow(label: 'Format', value: image.mimeType),
          if (output != null) ...[
            _InfoRow(label: 'Provider', value: output.provider),
            if (output.model?.isNotEmpty == true)
              _InfoRow(label: 'Model', value: output.model!),
            _InfoRow(label: 'Variation', value: '${output.variationIndex}'),
            if (output.editInstruction.trim().isNotEmpty)
              _InfoRow(label: 'Edit', value: output.editInstruction),
          ],
          if (image.parentImageId != null)
            const _InfoRow(
              label: 'Lineage',
              value: 'Edited from another generated thumbnail',
            ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Generated images are private to your account. Exporting requests '
            'device permissions only when you tap Save or Share.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ScSecondaryButton(
            label: 'Open project',
            icon: Icons.open_in_new,
            onPressed: () {
              final router = GoRouter.of(context);
              Navigator.of(context).pop();
              router.push('/projects/${image.projectId}');
            },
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
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
