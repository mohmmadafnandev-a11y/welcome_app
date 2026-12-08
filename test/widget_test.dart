import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/glass/glass_nav_bar.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('signed-out launch lands on login', (tester) async {
    final auth = FakeAuthService();
    final profile = FakeProfileService();

    await tester.pumpWidget(buildTestApp(auth: auth, profile: profile));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.byType(GlassNavBar), findsNothing);
    expect(find.text('Login'), findsOneWidget);
  });
}
