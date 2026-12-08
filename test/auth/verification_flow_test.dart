import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  testWidgets('unverified users are held on verification and can resend', (
    tester,
  ) async {
    final auth = FakeAuthService(user: testUser(verified: false));
    final profile = FakeProfileService();

    await tester.pumpWidget(buildTestApp(auth: auth, profile: profile));
    await tester.pumpAndSettle();

    expect(find.text('Verify your email'), findsOneWidget);
    expect(find.text('Recent projects'), findsNothing);

    await tester.tap(find.text('Resend verification email'));
    await tester.pumpAndSettle();

    expect(auth.verificationCalls, 1);
    expect(find.textContaining('Resend available in'), findsOneWidget);
  });

  testWidgets('verification check advances onboarding to the app', (
    tester,
  ) async {
    final auth = FakeAuthService(user: testUser(verified: false))
      ..verifyOnReload = true;
    final profile = FakeProfileService(
      profiles: [testProfile(termsAccepted: true)],
    );

    await tester.pumpWidget(buildTestApp(auth: auth, profile: profile));
    await tester.pumpAndSettle();

    expect(find.text('Verify your email'), findsOneWidget);

    await tester.tap(find.text("I've verified my email"));
    await tester.pumpAndSettle();

    expect(auth.reloadCalls, 1);
    expect(find.text('Recent projects'), findsOneWidget);
  });
}
