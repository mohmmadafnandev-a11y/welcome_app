import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/theme/app_theme.dart';
import 'package:stillcraft/features/generation/presentation/widgets/before_after_slider.dart';

import '../support/fakes.dart';

Widget sliderApp({double width = 400}) {
  return ProviderScope(
    overrides: testOverrides(
      auth: FakeAuthService(user: testUser()),
      profile: FakeProfileService(profiles: [testProfile()]),
    ),
    child: MaterialApp(
      theme: scTheme(Brightness.light),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: const BeforeAfterSlider(
              beforePath: 'uid/projects/p1/generated/before.png',
              afterPath: 'uid/projects/p1/generated/after.png',
              aspectRatio: 16 / 9,
            ),
          ),
        ),
      ),
    ),
  );
}

Semantics semanticsOf(WidgetTester tester) {
  return tester.widget<Semantics>(
    find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label == 'Before and after comparison',
    ),
  );
}

void main() {
  testWidgets('starts centred and exposes a real comparison value', (
    tester,
  ) async {
    await tester.pumpWidget(sliderApp());
    await tester.pump();

    expect(semanticsOf(tester).properties.value, '50 percent before');
    expect(find.text('Before'), findsOneWidget);
    expect(find.text('After'), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator), findsOneWidget);
  });

  testWidgets('dragging right reveals more of the original image', (
    tester,
  ) async {
    await tester.pumpWidget(sliderApp());
    await tester.pump();

    await tester.drag(find.byType(BeforeAfterSlider), const Offset(100, 0));
    await tester.pump();

    final value = semanticsOf(tester).properties.value!;
    final percent = int.parse(value.split(' ').first);
    expect(percent, greaterThan(50));

    await tester.drag(find.byType(BeforeAfterSlider), const Offset(-200, 0));
    await tester.pump();
    final afterLeft = int.parse(
      semanticsOf(tester).properties.value!.split(' ').first,
    );
    expect(afterLeft, lessThan(percent));
    expect(afterLeft, 2);
    expect(find.text('Before'), findsNothing);
    expect(find.text('After'), findsOneWidget);
  });

  testWidgets('tapping the surface moves the divider', (tester) async {
    await tester.pumpWidget(sliderApp());
    await tester.pump();

    final box = tester.getRect(find.byType(BeforeAfterSlider));
    await tester.tapAt(Offset(box.left + box.width * 0.8, box.center.dy));
    await tester.pump();

    expect(semanticsOf(tester).properties.value, '80 percent before');
  });

  testWidgets('renders without overflow at a small width', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(320, 500);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(sliderApp(width: 280));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(BeforeAfterSlider), findsOneWidget);
  });
}
