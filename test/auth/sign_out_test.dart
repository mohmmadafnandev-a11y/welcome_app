import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/glass/glass_nav_bar.dart';
import 'package:stillcraft/core/widgets/buttons/sc_primary_button.dart';
import 'package:stillcraft/features/settings/presentation/settings_screen.dart';

import '../support/fakes.dart';

void main() {
  testWidgets('sign out from settings returns to login', (tester) async {
    final auth = FakeAuthService(user: testUser());
    final profile = FakeProfileService(profiles: [testProfile()]);

    await tester.pumpWidget(buildTestApp(auth: auth, profile: profile));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(GlassNavBar),
        matching: find.text('Settings'),
      ),
    );
    await tester.pumpAndSettle();

    final settingsScrollable = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(settingsScrollable).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(find.text('Sign out?'), findsOneWidget);

    await tester.tap(find.widgetWithText(ScPrimaryButton, 'Sign out'));
    await tester.pumpAndSettle();

    expect(auth.signOutCalls, 1);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('profile creation is idempotent across sessions', (tester) async {
    final auth = FakeAuthService(user: testUser());
    final profile = FakeProfileService();

    await tester.pumpWidget(buildTestApp(auth: auth, profile: profile));
    await tester.pumpAndSettle();

    // Rebuild from scratch to simulate a second app session.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(buildTestApp(auth: auth, profile: profile));
    await tester.pumpAndSettle();

    expect(profile.ensureCalls, 2);
    expect(profile.profiles.length, 1);
    expect(profile.profiles.values.single.uid, testUser().uid);
  });
}
