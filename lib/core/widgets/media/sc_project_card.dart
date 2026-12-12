import 'package:flutter/material.dart';

import '../../motion/sc_pressable.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../utils/relative_time.dart';
import '../media/sc_remote_image.dart';
import '../../../features/projects/domain/project.dart';

/// Image-first project card. Shows a truthful draft placeholder until a
/// generated cover exists; reference images are never presented as thumbnails.
class ScProjectCard extends StatelessWidget {
  const ScProjectCard({
    super.key,
    required this.project,
    required this.onOpen,
    required this.onMenu,
    this.subtitle,
  });

  final Project project;
  final VoidCallback onOpen;
  final VoidCallback onMenu;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final textTheme = Theme.of(context).textTheme;
    final caption = subtitle ?? relativeTime(project.createdAt);

    final content = Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (project.hasPreview)
                  ScStorageImage(
                    storagePath: project.coverImagePath!,
                    cacheWidth: 640,
                    iconSize: 30,
                    semanticLabel: project.displayTitle,
                  )
                else
                  ColoredBox(
                    color: colors.surfaceHigh,
                    child: Center(
                      child: Icon(
                        Icons.crop_16_9_rounded,
                        size: 30,
                        color: colors.onSurfaceVariant.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                Positioned(
                  left: 8,
                  top: 8,
                  child: _StatusBadge(label: project.statusLabel),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          project.displayTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: IconButton(
                        onPressed: onMenu,
                        tooltip: 'Project options',
                        padding: EdgeInsets.zero,
                        iconSize: 20,
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.more_horiz,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                if (caption.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return ScPressable(
      onTap: onOpen,
      onLongPress: onMenu,
      borderRadius: AppRadii.allMd,
      child: content,
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceLowest.withValues(alpha: 0.82),
        borderRadius: AppRadii.pill,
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

/// Static skeleton with the same geometry as [ScProjectCard].
class ScProjectCardSkeleton extends StatelessWidget {
  const ScProjectCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final bone = colors.surfaceHigh;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.3)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: ColoredBox(color: bone),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(
                  widthFactor: 0.84,
                  child: Container(
                    height: 12,
                    decoration: BoxDecoration(
                      color: bone,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FractionallySizedBox(
                  widthFactor: 0.52,
                  child: Container(
                    height: 9,
                    decoration: BoxDecoration(
                      color: bone.withValues(alpha: 0.7),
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
