import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stillcraft/core/glass/glass_nav_bar.dart';
import 'package:stillcraft/core/theme/app_theme.dart';
import 'package:stillcraft/features/auth/presentation/register_screen.dart';
import 'package:stillcraft/features/auth/presentation/terms_screen.dart';
import 'package:stillcraft/features/billing/application/billing_providers.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';
import 'package:stillcraft/services/profile/profile_providers.dart';

import '../support/fakes.dart';

Widget harness(Widget screen, FakeAuthService auth) {
  return ProviderScope(
    overrides: [
      appEnvironmentProvider.overrideWithValue(testEnvironment()),
      authServiceProvider.overrideWithValue(auth),
      profileServiceProvider.overrideWithValue(FakeProfileService()),
      billingRepositoryProvider.overrideWithValue(FakeBillingRepository()),
    ],
    child: MaterialApp(theme: scTheme(Brightness.dark), home: screen),
  );
}

void useSmallPhone(WidgetTester tester) {
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(320, 640);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('register fits a 320dp screen at 1.3x text', (tester) async {
    useSmallPhone(tester);

    await tester.pumpWidget(harness(const RegisterScreen(), FakeAuthService()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Create your account'), findsOneWidget);
  });

  testWidgets('terms screen fits a 320dp screen at 1.3x text', (tester) async {
    useSmallPhone(tester);

    await tester.pumpWidget(
      harness(const TermsScreen(), FakeAuthService(user: testUser())),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Before we get started'), findsOneWidget);
    expect(find.text('Accept and continue'), findsOneWidget);
  });

  testWidgets('settings fits a 320dp screen at 1.3x text', (tester) async {
    useSmallPhone(tester);

    await tester.pumpWidget(
      buildTestApp(
        auth: FakeAuthService(user: testUser()),
        profile: FakeProfileService(profiles: [testProfile()]),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(GlassNavBar),
        matching: find.text('Settings'),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('System default'), findsOneWidget);
  });
}
