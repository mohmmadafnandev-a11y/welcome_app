import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A freehand mask stroke in normalized image space (0..1 on both axes).
@immutable
class MaskStroke {
  const MaskStroke({required this.points, required this.width});

  final List<Offset> points;

  /// Brush width as a fraction of the image width.
  final double width;

  MaskStroke copyWith({List<Offset>? points}) {
    return MaskStroke(points: points ?? this.points, width: width);
  }
}

/// Maps a pointer position inside the displayed canvas to image-normalized
/// coordinates. The canvas always has the source image's aspect ratio, so this
/// is a direct scale and never depends on zoom.
Offset normalizePoint(Offset local, Size canvas) {
  if (canvas.width <= 0 || canvas.height <= 0) return Offset.zero;
  return Offset(
    (local.dx / canvas.width).clamp(0.0, 1.0),
    (local.dy / canvas.height).clamp(0.0, 1.0),
  );
}

Offset denormalizePoint(Offset normalized, Size canvas) {
  return Offset(normalized.dx * canvas.width, normalized.dy * canvas.height);
}

/// Builds a real white-on-black PNG mask at the source image resolution.
/// The configured SiliconFlow endpoint does not accept masks; the PNG is kept
/// as editing intent and for a future mask-capable provider.
Future<Uint8List> renderMaskPng({
  required Size imageSize,
  required List<MaskStroke> strokes,
}) async {
  final width = imageSize.width.round().clamp(1, 4096);
  final height = imageSize.height.round().clamp(1, 4096);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = Colors.black,
  );
  final paint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  for (final stroke in strokes) {
    if (stroke.points.isEmpty) continue;
    paint.strokeWidth = (stroke.width * width).clamp(1.0, width.toDouble());
    if (stroke.points.length == 1) {
      final point = denormalizePoint(
        stroke.points.first,
        Size(width.toDouble(), height.toDouble()),
      );
      canvas.drawCircle(
        point,
        paint.strokeWidth / 2,
        Paint()..color = Colors.white,
      );
      continue;
    }
    final path = Path()
      ..moveTo(stroke.points.first.dx * width, stroke.points.first.dy * height);
    for (final point in stroke.points.skip(1)) {
      path.lineTo(point.dx * width, point.dy * height);
    }
    canvas.drawPath(path, paint);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  if (data == null) {
    throw StateError('The mask could not be encoded.');
  }
  return data.buffer.asUint8List();
}

/// Decodes only the dimensions and a bounded preview of the source image.
Future<({Size size, ui.Image image})> decodeSourceImage(
  Uint8List bytes, {
  int maxPreviewWidth = 1600,
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  final sourceSize = Size(
    descriptor.width.toDouble(),
    descriptor.height.toDouble(),
  );
  final codec = await descriptor.instantiateCodec(
    targetWidth: descriptor.width > maxPreviewWidth
        ? maxPreviewWidth
        : descriptor.width,
  );
  final frame = await codec.getNextFrame();
  descriptor.dispose();
  buffer.dispose();
  return (size: sourceSize, image: frame.image);
}

class MaskPainter extends CustomPainter {
  MaskPainter({required this.strokes, required this.activeStroke});

  final List<MaskStroke> strokes;
  final MaskStroke? activeStroke;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final outline = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final stroke in [...strokes, ?activeStroke]) {
      if (stroke.points.isEmpty) continue;
      fill.strokeWidth = (stroke.width * size.width).clamp(1.0, size.width);
      outline.strokeWidth = 1.2;
      if (stroke.points.length == 1) {
        final point = denormalizePoint(stroke.points.first, size);
        canvas.drawCircle(
          point,
          fill.strokeWidth / 2,
          fill..style = PaintingStyle.fill,
        );
        canvas.drawCircle(
          point,
          fill.strokeWidth / 2,
          outline..style = PaintingStyle.stroke,
        );
        fill.style = PaintingStyle.stroke;
        continue;
      }
      final path = Path()
        ..moveTo(
          stroke.points.first.dx * size.width,
          stroke.points.first.dy * size.height,
        );
      for (final point in stroke.points.skip(1)) {
        path.lineTo(point.dx * size.width, point.dy * size.height);
      }
      canvas.drawPath(path, fill);
      canvas.drawPath(path, outline);
    }
  }

  @override
  bool shouldRepaint(covariant MaskPainter oldDelegate) => true;
}
