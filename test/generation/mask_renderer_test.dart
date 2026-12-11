import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/features/generation/application/mask_renderer.dart';

int _readInt32(Uint8List bytes, int offset) {
  return (bytes[offset] << 24) |
      (bytes[offset + 1] << 16) |
      (bytes[offset + 2] << 8) |
      bytes[offset + 3];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('normalized mask coordinates', () {
    test('maps the displayed canvas onto image space', () {
      const canvas = Size(400, 200);
      expect(normalizePoint(Offset.zero, canvas), Offset.zero);
      expect(
        normalizePoint(const Offset(200, 100), canvas),
        const Offset(0.5, 0.5),
      );
      expect(
        normalizePoint(const Offset(400, 200), canvas),
        const Offset(1, 1),
      );
    });

    test('clamps touches outside the canvas', () {
      const canvas = Size(100, 50);
      expect(normalizePoint(const Offset(-30, -10), canvas), Offset.zero);
      expect(
        normalizePoint(const Offset(300, 900), canvas),
        const Offset(1, 1),
      );
      expect(normalizePoint(const Offset(10, 10), Size.zero), Offset.zero);
      expect(
        normalizePoint(const Offset(10, 10), const Size(0, 50)),
        Offset.zero,
      );
    });

    test('denormalize is the inverse used for painting', () {
      const canvas = Size(320, 180);
      const normalized = Offset(0.25, 0.75);
      expect(denormalizePoint(normalized, canvas), const Offset(80, 135));
    });
  });

  group('renderMaskPng', () {
    test('renders a real PNG at the source resolution', () async {
      final bytes = await renderMaskPng(
        imageSize: const Size(64, 32),
        strokes: [
          MaskStroke(
            points: const [Offset(0.1, 0.5), Offset(0.9, 0.5)],
            width: 0.1,
          ),
        ],
      );

      expect(bytes.length, greaterThan(8));
      expect(bytes.sublist(0, 8), [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
      ]);
      expect(_readInt32(bytes, 16), 64);
      expect(_readInt32(bytes, 20), 32);
    });

    test('handles single-point strokes and empty stroke lists', () async {
      final dot = await renderMaskPng(
        imageSize: const Size(16, 16),
        strokes: [
          MaskStroke(points: const [Offset(0.5, 0.5)], width: 0.2),
        ],
      );
      expect(_readInt32(dot, 16), 16);

      final empty = await renderMaskPng(
        imageSize: const Size(8, 8),
        strokes: const [],
      );
      expect(_readInt32(empty, 16), 8);
      expect(_readInt32(empty, 20), 8);
    });

    test('clamps a huge source size to the supported maximum', () async {
      final bytes = await renderMaskPng(
        imageSize: const Size(9000, 12),
        strokes: const [],
      );
      expect(_readInt32(bytes, 16), 4096);
      expect(_readInt32(bytes, 20), 12);
    });

    test('decodes the real source size without trusting the canvas', () async {
      final png = await renderMaskPng(
        imageSize: const Size(96, 54),
        strokes: const [],
      );
      final decoded = await decodeSourceImage(png);
      addTearDown(decoded.image.dispose);
      expect(decoded.size, const Size(96, 54));
      expect(decoded.image.width, 96);
      expect(decoded.image.height, 54);
    });
  });

  group('MaskPainter', () {
    test('paints strokes and the active stroke without throwing', () {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final painter = MaskPainter(
        strokes: [
          MaskStroke(
            points: const [Offset(0.1, 0.1), Offset(0.4, 0.6)],
            width: 0.08,
          ),
          MaskStroke(points: const [], width: 0.1),
        ],
        activeStroke: MaskStroke(points: const [Offset(0.5, 0.5)], width: 0.05),
      );

      painter.paint(canvas, const Size(200, 100));
      final picture = recorder.endRecording();
      picture.dispose();

      expect(MaskPainter(strokes: const [], activeStroke: null), isNotNull);
    });
  });
}
