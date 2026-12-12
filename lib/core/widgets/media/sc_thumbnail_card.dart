import 'package:flutter/material.dart';

import '../../motion/sc_pressable.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

/// Image-first 16:9 project card. Renders a placeholder when no image is
/// available; no network fetching is performed here.
class ScThumbnailCard extends StatelessWidget {
  const ScThumbnailCard({
    super.key,
    required this.title,
    this.subtitle,
    this.image,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final ImageProvider? image;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final textTheme = Theme.of(context).textTheme;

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
            child: ColoredBox(
              color: colors.surfaceHigh,
              child: image == null
                  ? Icon(
                      Icons.image_outlined,
                      size: 28,
                      color: colors.onSurfaceVariant.withValues(alpha: 0.6),
                    )
                  : Image(image: image!, fit: BoxFit.cover),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) {
      return content;
    }
    return ScPressable(
      onTap: onTap,
      borderRadius: AppRadii.allMd,
      child: content,
    );
  }
}
