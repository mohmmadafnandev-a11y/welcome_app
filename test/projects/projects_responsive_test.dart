import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  final sizes = <Size>[
    const Size(320, 640),
    const Size(360, 800),
    const Size(393, 852),
    const Size(430, 932),
    const Size(900, 1200),
  ];

  for (final size in sizes) {
    testWidgets('projects survive ${size.width.toInt()}dp at 1.3x text', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final projects = FakeProjectRepository(
        projects: [
          testProject(
            id: 'p1',
            videoTitle: 'A long project title that should wrap safely',
            imageQuantity: 5,
          ),
        ],
      );

      await tester.pumpWidget(
        buildTestApp(
          auth: FakeAuthService(user: testUser()),
          profile: FakeProfileService(profiles: [testProfile()]),
          projects: projects,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Recent projects'), findsOneWidget);

      await tester.tap(find.textContaining('A long project title'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Project information'), findsOneWidget);
      expect(find.text('5X'), findsOneWidget);
    });
  }

  testWidgets('create form renders at 320dp with 1.3x text', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Create thumbnail').first);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('New project'), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
