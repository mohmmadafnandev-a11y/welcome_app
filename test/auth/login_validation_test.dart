import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stillcraft/core/theme/app_theme.dart';
import 'package:stillcraft/core/widgets/inputs/sc_text_field.dart';
import 'package:stillcraft/features/auth/presentation/login_screen.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';

import 'package:stillcraft/core/config/failures.dart';

import '../support/fakes.dart';

Widget harness(FakeAuthService auth) {
  return ProviderScope(
    overrides: [
      appEnvironmentProvider.overrideWithValue(testEnvironment()),
      authServiceProvider.overrideWithValue(auth),
    ],
    child: MaterialApp(
      theme: scTheme(Brightness.dark),
      home: const LoginScreen(),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('empty login shows validation and never calls the service', (
    tester,
  ) async {
    final auth = FakeAuthService();
    await tester.pumpWidget(harness(auth));

    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter a password.'), findsOneWidget);
    expect(auth.signInCalls, 0);
  });

  testWidgets('invalid email and short password are rejected', (tester) async {
    final auth = FakeAuthService();
    await tester.pumpWidget(harness(auth));

    final fields = find.byType(ScTextField);
    await tester.enterText(fields.at(0), 'not-an-email');
    await tester.enterText(fields.at(1), 'short');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    expect(auth.signInCalls, 0);
  });

  testWidgets('valid credentials reach the auth service once', (tester) async {
    final auth = FakeAuthService();
    await tester.pumpWidget(harness(auth));

    final fields = find.byType(ScTextField);
    await tester.enterText(fields.at(0), 'creator@stillcraft.studio');
    await tester.enterText(fields.at(1), 'longenough');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(auth.signInCalls, 1);
  });

  testWidgets('service failures surface a safe message', (tester) async {
    final auth = FakeAuthService()
      ..failNext = const AuthFailure(
        AuthFailureCode.invalidCredentials,
        'Email or password is incorrect.',
      );
    await tester.pumpWidget(harness(auth));

    final fields = find.byType(ScTextField);
    await tester.enterText(fields.at(0), 'creator@stillcraft.studio');
    await tester.enterText(fields.at(1), 'longenough');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
  });
}
