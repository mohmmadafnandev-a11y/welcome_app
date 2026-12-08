import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stillcraft/core/theme/app_theme.dart';
import 'package:stillcraft/core/widgets/buttons/sc_primary_button.dart';
import 'package:stillcraft/core/widgets/inputs/sc_text_field.dart';
import 'package:stillcraft/features/auth/presentation/register_screen.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';

import '../support/fakes.dart';

Widget harness(FakeAuthService auth) {
  return ProviderScope(
    overrides: [
      appEnvironmentProvider.overrideWithValue(testEnvironment()),
      authServiceProvider.overrideWithValue(auth),
    ],
    child: MaterialApp(
      theme: scTheme(Brightness.dark),
      home: const RegisterScreen(),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('mismatched passwords block registration', (tester) async {
    final auth = FakeAuthService();
    await tester.pumpWidget(harness(auth));

    final fields = find.byType(ScTextField);
    await tester.enterText(fields.at(0), 'Alex Mercer');
    await tester.enterText(fields.at(1), 'creator@stillcraft.studio');
    await tester.enterText(fields.at(2), 'longenough');
    await tester.enterText(fields.at(3), 'different');
    await tester.ensureVisible(find.byType(ScPrimaryButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ScPrimaryButton));
    await tester.pumpAndSettle();

    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(auth.registerCalls, 0);
  });

  testWidgets('valid registration calls the service once', (tester) async {
    final auth = FakeAuthService();
    await tester.pumpWidget(harness(auth));

    final fields = find.byType(ScTextField);
    await tester.enterText(fields.at(0), 'Alex Mercer');
    await tester.enterText(fields.at(1), 'creator@stillcraft.studio');
    await tester.enterText(fields.at(2), 'longenough');
    await tester.enterText(fields.at(3), 'longenough');
    await tester.ensureVisible(find.byType(ScPrimaryButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ScPrimaryButton));
    await tester.pumpAndSettle();

    expect(auth.registerCalls, 1);
  });
}
