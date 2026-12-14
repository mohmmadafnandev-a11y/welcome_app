import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/motion/sc_pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/layout/sc_sliver_page.dart';
import '../../../core/widgets/media/sc_remote_image.dart';
import '../../../core/widgets/selection/sc_segmented_control.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../projects/application/project_providers.dart';
import '../../projects/data/project_failures.dart';
import '../../projects/domain/project_image.dart';
import '../../projects/domain/project_preferences.dart';
import '../../projects/presentation/widgets/image_details_sheet.dart';
import '../../projects/presentation/widgets/project_grid.dart';
import 'widgets/sample_showcase.dart';

class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends ConsumerState<GalleryScreen> {
  ProjectImageKind _kind = ProjectImageKind.generated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final images = ref.watch(galleryImagesProvider(_kind));

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ScSliverPage(
        onRefresh: () async {
          ref.invalidate(galleryImagesProvider(_kind));
          try {
            await ref.read(galleryImagesProvider(_kind).future);
          } catch (_) {
            // The error state is rendered from the provider.
          }
        },
        slivers: [
          SliverToBoxAdapter(
            child: Text('Gallery', style: theme.textTheme.headlineLarge),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
          SliverToBoxAdapter(
            child: ScSegmentedControl(
              segments: const ['Generated', 'Uploaded'],
              selectedIndex: _kind == ProjectImageKind.generated ? 0 : 1,
              onChanged: (index) {
                setState(() {
                  _kind = index == 0
                      ? ProjectImageKind.generated
                      : ProjectImageKind.uploaded;
                });
              },
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 22)),
          ...images.when(
            loading: () => [_skeletonGrid(context)],
            error: (error, stackTrace) => [
              SliverToBoxAdapter(
                child: ScErrorState(
                  title: 'Images could not load',
                  message: projectErrorMessage(error),
                  onRetry: () => ref.invalidate(galleryImagesProvider(_kind)),
                ),
              ),
            ],
            data: (items) {
              if (items.isEmpty) {
                return [
                  SliverToBoxAdapter(
                    child: _kind == ProjectImageKind.generated
                        ? ScEmptyState(
                            icon: Icons.auto_awesome_outlined,
                            title: 'No generated thumbnails yet',
                            message:
                                'Generate thumbnails from a project and they '
                                'will appear here.',
                            action: SizedBox(
                              width: 240,
                              child: ScPrimaryButton(
                                label: 'Create project',
                                icon: Icons.add,
                                onPressed: () => context.push('/projects/new'),
                              ),
                            ),
                          )
                        : ScEmptyState(
                            icon: Icons.image_outlined,
                            title: 'No uploaded images',
                            message:
                                'Reference photos you upload to a project '
                                'will appear here.',
                            action: SizedBox(
                              width: 240,
                              child: ScPrimaryButton(
                                label: 'Create project',
                                icon: Icons.add,
                                onPressed: () => context.push('/projects/new'),
                              ),
                            ),
                          ),
                  ),
                  if (_kind == ProjectImageKind.generated)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(top: AppSpacing.xl),
                        child: SampleThumbnailShowcase(),
                      ),
                    ),
                ];
              }
              return [_imageGrid(context, items)];
            },
          ),
        ],
      ),
    );
  }

  static Widget _skeletonGrid(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        return SliverGrid(
          gridDelegate: galleryGridDelegate(
            context,
            constraints.crossAxisExtent,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => const _GallerySkeleton(),
            childCount: 6,
          ),
        );
      },
    );
  }

  Widget _imageGrid(BuildContext context, List<ProjectImage> images) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        return SliverGrid(
          gridDelegate: galleryGridDelegate(
            context,
            constraints.crossAxisExtent,
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final image = images[index];
            return _GalleryImageCard(
              key: ValueKey(image.id),
              image: image,
              onTap: () {
                if (image.isGenerated) {
                  context.push('/images/${image.id}');
                } else {
                  showImageDetailsSheet(context: context, image: image);
                }
              },
            );
          }, childCount: images.length),
        );
      },
    );
  }
}

class _GalleryImageCard extends StatelessWidget {
  const _GalleryImageCard({
    super.key,
    required this.image,
    required this.onTap,
  });

  final ProjectImage image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final meta = image.isGenerated
        ? 'Generated'
        : (image.category?.label ?? ReferenceCategory.other.label);

    final content = Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ScStorageImage(
                  storagePath: image.storagePath,
                  cacheWidth: 480,
                  iconSize: 26,
                  semanticLabel: image.projectDisplayTitle,
                ),
                Positioned(
                  left: 8,
                  top: 8,
                  child: _TypeBadge(
                    label: image.isGenerated ? 'Generated' : 'Reference',
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  image.projectDisplayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '$meta · ${relativeTime(image.createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return ScPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: content,
    );
  }
}

class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceLowest.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: colors.onSurface, fontSize: 10),
      ),
    );
  }
}

class _GallerySkeleton extends StatelessWidget {
  const _GallerySkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.3)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: ColoredBox(color: colors.surfaceHigh)),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(
                  widthFactor: 0.8,
                  child: Container(
                    height: 11,
                    decoration: BoxDecoration(
                      color: colors.surfaceHigh,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                FractionallySizedBox(
                  widthFactor: 0.55,
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors.surfaceHigh.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
