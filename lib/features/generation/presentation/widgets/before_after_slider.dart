import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/widgets/media/sc_remote_image.dart';

/// Drag divider comparison over two real private images.
class BeforeAfterSlider extends StatefulWidget {
  const BeforeAfterSlider({
    super.key,
    required this.beforePath,
    required this.afterPath,
    required this.aspectRatio,
    this.beforeLabel = 'Before',
    this.afterLabel = 'After',
  });

  final String beforePath;
  final String afterPath;
  final double aspectRatio;
  final String beforeLabel;
  final String afterLabel;

  @override
  State<BeforeAfterSlider> createState() => _BeforeAfterSliderState();
}

class _BeforeAfterSliderState extends State<BeforeAfterSlider> {
  static const double _step = 0.08;

  double _position = 0.5;

  void _update(double dx, double width) {
    if (width <= 0) return;
    setState(() => _position = (dx / width).clamp(0.02, 0.98));
  }

  static String _labelAt(double position) =>
      '${(position * 100).round()} percent before';

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Semantics(
          slider: true,
          label: 'Before and after comparison',
          value: _labelAt(_position),
          increasedValue: _labelAt(math.min(0.98, _position + _step)),
          decreasedValue: _labelAt(math.max(0.02, _position - _step)),
          onIncrease: () =>
              setState(() => _position = math.min(0.98, _position + _step)),
          onDecrease: () =>
              setState(() => _position = math.max(0.02, _position - _step)),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (details) =>
                _update(details.localPosition.dx, width),
            onTapDown: (details) => _update(details.localPosition.dx, width),
            child: ClipRRect(
              borderRadius: AppRadii.allLg,
              child: AspectRatio(
                aspectRatio: widget.aspectRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ScStorageImage(
                      storagePath: widget.afterPath,
                      fit: BoxFit.cover,
                      cacheWidth: 1400,
                      iconSize: 32,
                    ),
                    ClipRect(
                      clipper: _LeftClipper(_position),
                      child: ScStorageImage(
                        storagePath: widget.beforePath,
                        fit: BoxFit.cover,
                        cacheWidth: 1400,
                        iconSize: 32,
                      ),
                    ),
                    _Label(
                      text: widget.beforeLabel,
                      alignment: Alignment.topLeft,
                      visible: _position > 0.12,
                    ),
                    _Label(
                      text: widget.afterLabel,
                      alignment: Alignment.topRight,
                      visible: _position < 0.88,
                    ),
                    Positioned(
                      left: width * _position - 1,
                      top: 0,
                      bottom: 0,
                      child: Container(width: 2, color: Colors.white),
                    ),
                    Positioned(
                      left: width * _position - 22,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                          child: const Icon(
                            Icons.drag_indicator,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LeftClipper extends CustomClipper<Rect> {
  const _LeftClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(covariant _LeftClipper oldClipper) =>
      oldClipper.fraction != fraction;
}

class _Label extends StatelessWidget {
  const _Label({
    required this.text,
    required this.alignment,
    required this.visible,
  });

  final String text;
  final Alignment alignment;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.5),
            borderRadius: AppRadii.pill,
          ),
          child: Text(
            text,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: Colors.white),
          ),
        ),
      ),
    );
  }
}
