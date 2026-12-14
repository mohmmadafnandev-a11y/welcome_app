import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';

/// Original demonstration artwork shown below an empty gallery.
///
/// These are bundled assets, never projects or images from the signed-in
/// account. Every tile is labelled "Sample" so it can't be mistaken for user
/// content.
class SampleThumbnailShowcase extends StatelessWidget {
  const SampleThumbnailShowcase({super.key});

  static const _samples = <({String asset, String label})>[
    (asset: 'assets/samples/showcase/comparison.jpg', label: 'Comparison'),
    (asset: 'assets/samples/showcase/mystery.jpg', label: 'Mystery'),
    (asset: 'assets/samples/showcase/growth.jpg', label: 'Business growth'),
    (
      asset: 'assets/samples/showcase/gaming-reaction.jpg',
      label: 'Gaming reaction',
    ),
    (asset: 'assets/samples/showcase/science.jpg', label: 'Science explainer'),
    (
      asset: 'assets/samples/showcase/gaming-comparison.jpg',
      label: 'Gaming comparison',
    ),
    (asset: 'assets/samples/showcase/tech-review.jpg', label: 'Tech review'),
    (asset: 'assets/samples/showcase/finance.jpg', label: 'Finance exposé'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Example thumbnails', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          'Illustrative artwork bundled with StillCraft. '
          'It is not part of your account.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 680 ? 4 : 2;
            const gap = AppSpacing.md;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final sample in _samples)
                  SizedBox(
                    width: width,
                    child: _SampleTile(
                      asset: sample.asset,
                      label: sample.label,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SampleTile extends StatelessWidget {
  const _SampleTile({required this.asset, required this.label});

  final String asset;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);

    return Semantics(
      image: true,
      label: 'Sample artwork: $label',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: AppRadii.allMd,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    asset,
                    fit: BoxFit.cover,
                    cacheWidth: 720,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.canvas.withValues(alpha: 0.78),
                        borderRadius: AppRadii.allSm,
                        border: Border.all(
                          color: colors.outlineVariant.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        'Sample',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurface,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(label, style: theme.textTheme.labelLarge),
        ],
      ),
    );
  }
}
