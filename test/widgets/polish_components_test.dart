import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/motion/sc_content_switcher.dart';
import 'package:stillcraft/core/motion/sc_motion.dart';
import 'package:stillcraft/core/scroll/sc_scroll_behavior.dart';
import 'package:stillcraft/core/theme/app_theme.dart';
import 'package:stillcraft/core/widgets/buttons/sc_primary_button.dart';
import 'package:stillcraft/core/widgets/buttons/sc_secondary_button.dart';
import 'package:stillcraft/core/widgets/selection/sc_segmented_control.dart';
import 'package:stillcraft/core/widgets/states/sc_empty_state.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: scTheme(Brightness.light),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('primary button shows progress and blocks taps while loading', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        ScPrimaryButton(label: 'Save', loading: true, onPressed: () => taps++),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(ScPrimaryButton));
    await tester.pump(const Duration(milliseconds: 300));
    expect(taps, 0);
  });

  testWidgets('secondary button blocks taps while loading', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        ScSecondaryButton(
          label: 'Cancel',
          loading: true,
          onPressed: () => taps++,
        ),
      ),
    );

    await tester.tap(find.byType(ScSecondaryButton));
    await tester.pump(const Duration(milliseconds: 300));
    expect(taps, 0);
  });

  testWidgets('compact empty state keeps a title, explanation and action', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        ScEmptyState(
          compact: true,
          icon: Icons.history,
          title: 'No edits yet',
          message: 'Open a thumbnail and choose Edit.',
          action: ScSecondaryButton(
            label: 'Open gallery',
            onPressed: () => taps++,
          ),
        ),
      ),
    );

    expect(find.text('No edits yet'), findsOneWidget);
    expect(find.text('Open a thumbnail and choose Edit.'), findsOneWidget);
    await tester.tap(find.text('Open gallery'));
    expect(taps, 1);
  });

  testWidgets('content switcher replaces the previous state', (tester) async {
    Widget build(String label) {
      return _app(
        SizedBox(
          width: 300,
          height: 200,
          child: ScContentSwitcher(child: Text(label, key: ValueKey(label))),
        ),
      );
    }

    await tester.pumpWidget(build('Loading'));
    await tester.pumpWidget(build('Content'));
    await tester.pumpAndSettle();

    expect(find.text('Content'), findsOneWidget);
    expect(find.text('Loading'), findsNothing);
  });

  testWidgets('disabled segmented control never reports a change', (
    tester,
  ) async {
    var changes = 0;
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 320,
          child: ScSegmentedControl(
            segments: const ['One', 'Two'],
            selectedIndex: 0,
            enabled: false,
            onChanged: (_) => changes++,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    expect(changes, 0);
  });

  testWidgets('motion respects the reduce-motion setting', (tester) async {
    bool? reduced;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              reduced = ScMotion.reduceMotion(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(reduced, isTrue);
  });

  testWidgets('scroll behaviour uses bouncing physics on every platform', (
    tester,
  ) async {
    ScrollPhysics? physics;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            physics = const ScScrollBehavior().getScrollPhysics(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(physics, isA<BouncingScrollPhysics>());
  });
}
