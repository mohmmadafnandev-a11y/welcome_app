import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

/// Square reference-image tile with an optional remove action.
class ScReferenceTile extends StatelessWidget {
  const ScReferenceTile({
    super.key,
    this.image,
    this.label,
    this.onRemove,
    this.onTap,
    this.size = 96,
  });

  final ImageProvider? image;
  final String? label;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Stack(
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: colors.surfaceHigh,
                  borderRadius: AppRadii.allMd,
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    child: image == null
                        ? Icon(
                            Icons.add_photo_alternate_outlined,
                            color: colors.onSurfaceVariant,
                          )
                        : Image(image: image!, fit: BoxFit.cover),
                  ),
                ),
              ),
              if (onRemove != null)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Material(
                    color: colors.canvas.withValues(alpha: 0.72),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onRemove,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.close,
                          size: 16,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (label != null) ...[
          const SizedBox(height: 6),
          SizedBox(
            width: size,
            child: Text(
              label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ],
    );
  }
}
