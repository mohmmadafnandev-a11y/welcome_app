import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/glass/glass_config.dart';
import 'package:stillcraft/core/glass/glass_surface.dart';
import 'package:stillcraft/core/glass/glass_tokens.dart';
import 'package:stillcraft/core/theme/app_theme.dart';

Widget harness(GlassQuality quality) {
  return ProviderScope(
    overrides: [glassQualityProvider.overrideWithValue(quality)],
    child: MaterialApp(
      theme: scTheme(Brightness.dark),
      home: const Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            height: 80,
            child: GlassSurface(child: Center(child: Text('glass'))),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('full quality renders one blur layer', (tester) async {
    await tester.pumpWidget(harness(GlassQuality.full));
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.text('glass'), findsOneWidget);
    expect(GlassStyles.blurSigma(GlassQuality.full), greaterThan(0));
  });

  testWidgets('reduced quality still uses blur but less of it', (tester) async {
    await tester.pumpWidget(harness(GlassQuality.reduced));
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(
      GlassStyles.blurSigma(GlassQuality.reduced),
      lessThan(GlassStyles.blurSigma(GlassQuality.full)),
    );
  });

  testWidgets('off quality falls back to an opaque surface', (tester) async {
    await tester.pumpWidget(harness(GlassQuality.off));
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.text('glass'), findsOneWidget);
  });
}
