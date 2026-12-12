import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../motion/sc_motion.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../../features/projects/application/project_providers.dart';

/// Decodes remote images at a bounded resolution and shows a quiet placeholder
/// while loading or when the signed URL can no longer be fetched.
///
/// The bitmap fades in once decoded and [gaplessPlayback] prevents a flash
/// when a signed URL is refreshed in place.
class ScRemoteImage extends StatelessWidget {
  const ScRemoteImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.cacheWidth = 640,
    this.iconSize = 24,
    this.semanticLabel,
  });

  final String url;
  final BoxFit fit;
  final int cacheWidth;
  final double iconSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final fade = ScMotion.resolve(context, const Duration(milliseconds: 200));

    return RepaintBoundary(
      child: Image.network(
        url,
        fit: fit,
        cacheWidth: cacheWidth,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        semanticLabel: semanticLabel,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          return Stack(
            fit: StackFit.expand,
            children: [
              _ImagePlaceholder(colors: colors, iconSize: iconSize),
              AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: fade,
                curve: ScMotion.enter,
                child: child,
              ),
            ],
          );
        },
        errorBuilder: (context, error, stackTrace) =>
            _ImagePlaceholder(colors: colors, iconSize: iconSize),
      ),
    );
  }
}

/// Resolves a private storage path to a signed URL, then renders it with a
/// bounded decode size. One signed URL is cached per path by the repository.
class ScStorageImage extends ConsumerWidget {
  const ScStorageImage({
    super.key,
    required this.storagePath,
    this.fit = BoxFit.cover,
    this.cacheWidth = 480,
    this.iconSize = 24,
    this.semanticLabel,
  });

  final String storagePath;
  final BoxFit fit;
  final int cacheWidth;
  final double iconSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(signedUrlProvider(storagePath));
    final colors = context.scColors;
    return url.when(
      data: (value) => ScRemoteImage(
        url: value,
        fit: fit,
        cacheWidth: cacheWidth,
        iconSize: iconSize,
        semanticLabel: semanticLabel,
      ),
      loading: () =>
          _ImagePlaceholder(colors: colors, iconSize: iconSize, loading: true),
      error: (error, stackTrace) =>
          _ImagePlaceholder(colors: colors, iconSize: iconSize),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({
    required this.colors,
    required this.iconSize,
    this.loading = false,
  });

  final ScColors colors;
  final double iconSize;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: colors.surfaceHigh,
      child: Center(
        child: loading
            ? SizedBox(
                width: iconSize * 0.8,
                height: iconSize * 0.8,
                child: CircularProgressIndicator(
                  strokeWidth: 1.6,
                  color: colors.onSurfaceVariant,
                ),
              )
            : Icon(
                Icons.image_outlined,
                size: iconSize,
                color: colors.onSurfaceVariant.withValues(alpha: 0.7),
              ),
      ),
    );
  }
}

/// Small inset frame used for image previews in sheets and cards.
class ScImageFrame extends StatelessWidget {
  const ScImageFrame({
    super.key,
    required this.child,
    this.aspectRatio = 16 / 9,
    this.borderRadius = AppRadii.allMd,
  });

  final Widget child;
  final double aspectRatio;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return ClipRRect(
      borderRadius: borderRadius,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: ColoredBox(color: colors.surfaceHigh, child: child),
      ),
    );
  }
}
