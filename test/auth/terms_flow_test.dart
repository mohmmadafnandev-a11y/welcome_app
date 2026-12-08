import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/glass/glass_nav_bar.dart';

import '../support/fakes.dart';

void main() {
  testWidgets('terms gate accepts once and then opens home', (tester) async {
    final auth = FakeAuthService(user: testUser());
    final profile = FakeProfileService(
      profiles: [testProfile(termsAccepted: false)],
    );

    await tester.pumpWidget(buildTestApp(auth: auth, profile: profile));
    await tester.pumpAndSettle();

    expect(find.text('Before we get started'), findsOneWidget);
    expect(find.text('Recent projects'), findsNothing);

    await tester.tap(find.text('Accept and continue'));
    await tester.pumpAndSettle();

    expect(profile.acceptCalls, 1);
    expect(profile.profiles.values.single.termsAccepted, isTrue);
    expect(find.text('Recent projects'), findsOneWidget);
    expect(find.byType(GlassNavBar), findsOneWidget);
    expect(find.text('Before we get started'), findsNothing);
  });
}
