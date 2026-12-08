import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/glass/glass_nav_bar.dart';
import 'package:stillcraft/core/theme/app_theme.dart';

Widget harness({
  required int currentIndex,
  required ValueChanged<int> onSelected,
}) {
  return ProviderScope(
    child: MaterialApp(
      theme: scTheme(Brightness.dark),
      home: Scaffold(
        body: Center(
          child: GlassNavBar(
            currentIndex: currentIndex,
            onDestinationSelected: onSelected,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('tapping a destination reports its index', (tester) async {
    int? selected;
    await tester.pumpWidget(
      harness(currentIndex: 0, onSelected: (index) => selected = index),
    );

    await tester.tap(find.text('Gallery'));
    await tester.pumpAndSettle();

    expect(selected, 1);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('tapping the active destination is ignored', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      harness(currentIndex: 0, onSelected: (_) => calls++),
    );

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    expect(calls, 0);
  });
}
