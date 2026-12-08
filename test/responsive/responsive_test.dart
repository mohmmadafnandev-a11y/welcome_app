import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/app/stillcraft_app.dart';
import 'package:stillcraft/core/glass/glass_nav_bar.dart';

void main() {
  final sizes = <Size>[
    const Size(320, 640),
    const Size(360, 800),
    const Size(412, 915),
    const Size(600, 960),
    const Size(900, 1200),
  ];

  for (final size in sizes) {
    testWidgets('renders without overflow at ${size.width.toInt()}dp', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const ProviderScope(child: StillCraftApp()));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(GlassNavBar), findsOneWidget);
      expect(find.text('Recent projects'), findsOneWidget);
    });
  }
}
