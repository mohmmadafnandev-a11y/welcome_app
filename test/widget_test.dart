import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/app/stillcraft_app.dart';
import 'package:stillcraft/core/glass/glass_nav_bar.dart';

void main() {
  testWidgets('app boots into the three-tab shell', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: StillCraftApp()));
    await tester.pumpAndSettle();

    expect(find.byType(GlassNavBar), findsOneWidget);
    expect(find.text('StillCraft'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Gallery'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });
}
