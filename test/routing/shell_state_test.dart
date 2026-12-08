import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/glass/glass_nav_bar.dart';
import 'package:stillcraft/features/home/presentation/home_screen.dart';

import '../support/fakes.dart';

Finder navLabel(String label) {
  return find.descendant(
    of: find.byType(GlassNavBar),
    matching: find.text(label),
  );
}

void main() {
  testWidgets('shell switches tabs and keeps visited branches alive', (
    tester,
  ) async {
    final auth = FakeAuthService(user: testUser());
    final profile = FakeProfileService(profiles: [testProfile()]);

    await tester.pumpWidget(buildTestApp(auth: auth, profile: profile));
    await tester.pumpAndSettle();

    expect(find.text('Recent projects'), findsOneWidget);

    await tester.tap(navLabel('Gallery'));
    await tester.pumpAndSettle();
    expect(find.text('No generated thumbnails yet'), findsOneWidget);

    // The home branch stays mounted while another branch is visible.
    expect(find.byType(HomeScreen, skipOffstage: false), findsOneWidget);

    await tester.tap(find.text('Uploaded'));
    await tester.pumpAndSettle();
    expect(find.text('No uploaded references yet'), findsOneWidget);

    await tester.tap(navLabel('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('System default'), findsOneWidget);

    await tester.tap(navLabel('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Recent projects'), findsOneWidget);
  });
}
