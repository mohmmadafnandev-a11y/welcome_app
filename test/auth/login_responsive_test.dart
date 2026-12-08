import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stillcraft/core/theme/app_theme.dart';
import 'package:stillcraft/features/auth/presentation/login_screen.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';

import '../support/fakes.dart';

Widget loginHarness({double keyboardInset = 0}) {
  final auth = FakeAuthService();
  return ProviderScope(
    overrides: [
      appEnvironmentProvider.overrideWithValue(testEnvironment()),
      authServiceProvider.overrideWithValue(auth),
    ],
    child: MaterialApp(
      theme: scTheme(Brightness.dark),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(viewInsets: EdgeInsets.only(bottom: keyboardInset)),
          child: child!,
        );
      },
      home: const LoginScreen(),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('login form stays usable with the keyboard open', (tester) async {
    await tester.pumpWidget(loginHarness(keyboardInset: 300));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    // The primary action remains reachable by scrolling.
    await tester.ensureVisible(find.text('Login'));
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 360.0, 393.0, 430.0, 800.0]) {
    testWidgets('login renders at ${width.toInt()}dp', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = Size(width, width >= 800 ? 1100 : 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(loginHarness());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Welcome back'), findsOneWidget);
    });
  }
}
