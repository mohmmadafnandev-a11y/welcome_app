import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/glass/glass_nav_bar.dart';
import 'package:stillcraft/core/glass/glass_surface.dart';
import 'package:stillcraft/core/theme/app_theme.dart';
import 'package:stillcraft/features/billing/application/billing_providers.dart';
import 'package:stillcraft/features/billing/data/billing_failures.dart';
import 'package:stillcraft/features/billing/presentation/billing_overview_screen.dart';
import 'package:stillcraft/features/billing/presentation/purchase_credits_screen.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';
import 'package:stillcraft/services/profile/profile_providers.dart';

import '../support/fakes.dart';

void useLargeSurface(WidgetTester tester) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(900, 2200);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> pumpApp(
  WidgetTester tester, {
  required FakeBillingRepository billing,
}) async {
  await tester.pumpWidget(
    buildTestApp(
      auth: FakeAuthService(user: testUser()),
      profile: FakeProfileService(profiles: [testProfile()]),
      billing: billing,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openOverviewFromHome(
  WidgetTester tester,
  FakeBillingRepository billing,
) async {
  useLargeSurface(tester);
  await pumpApp(tester, billing: billing);
  await tester.tap(find.byIcon(Icons.toll_outlined));
  await tester.pumpAndSettle();
}

Widget directApp({
  required Widget home,
  required FakeBillingRepository billing,
  FakeAuthService? auth,
}) {
  return ProviderScope(
    overrides: [
      appEnvironmentProvider.overrideWithValue(testEnvironment()),
      authServiceProvider.overrideWithValue(
        auth ?? FakeAuthService(user: testUser()),
      ),
      profileServiceProvider.overrideWithValue(
        FakeProfileService(profiles: [testProfile()]),
      ),
      billingRepositoryProvider.overrideWithValue(billing),
    ],
    child: MaterialApp(theme: scTheme(Brightness.dark), home: home),
  );
}

void main() {
  testWidgets('home shows the server balance and opens plan and credits', (
    tester,
  ) async {
    final billing = FakeBillingRepository();
    await openOverviewFromHome(tester, billing);

    expect(find.text('Credit balance'), findsOneWidget);
    expect(find.text('20'), findsWidgets);
    expect(find.text('Demo mode'), findsOneWidget);
    expect(find.text('How credits work'), findsOneWidget);
    expect(find.textContaining('never changes a balance'), findsOneWidget);
  });

  testWidgets('settings exposes the plan and balance row', (tester) async {
    useLargeSurface(tester);
    await pumpApp(tester, billing: FakeBillingRepository());

    await tester.tap(
      find.descendant(
        of: find.byType(GlassNavBar),
        matching: find.text('Settings'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Plan & credits'), findsOneWidget);
    expect(find.text('20 credits available'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);

    await tester.tap(find.text('Plan & credits'));
    await tester.pumpAndSettle();
    expect(find.text('Credit balance'), findsOneWidget);
  });

  testWidgets(
    'demo activation is labelled, confirmed and never called payment',
    (tester) async {
      final billing = FakeBillingRepository();
      await openOverviewFromHome(tester, billing);

      await tester.tap(find.text('View plans'));
      await tester.pumpAndSettle();
      expect(find.text('Plans'), findsOneWidget);
      expect(find.text('Current plan'), findsOneWidget);

      await tester.tap(find.text('Starter'));
      await tester.pumpAndSettle();
      expect(find.text('Monthly allowance to be announced'), findsOneWidget);
      expect(find.text('To be announced'), findsOneWidget);
      expect(find.textContaining('No payment is processed'), findsNothing);

      await tester.tap(find.text('Activate demo plan'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No payment is processed'), findsOneWidget);
      expect(find.textContaining('no card is requested'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(GlassSurface),
          matching: find.text('Activate demo plan'),
        ),
      );
      await tester.pumpAndSettle();

      expect(billing.upgradeCalls, 1);
      expect(billing.upgradedPlanIds, ['starter']);
      expect(
        find.text('Demo plan activated. No payment was processed.'),
        findsOneWidget,
      );
      expect(find.text('This is your current plan.'), findsOneWidget);
    },
  );

  testWidgets('a disabled demo server cannot activate a plan', (tester) async {
    final billing = FakeBillingRepository(demoMode: false);
    await openOverviewFromHome(tester, billing);

    await tester.tap(find.text('View plans'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Plan changes are unavailable'), findsOneWidget);

    await tester.tap(find.text('Pro'));
    await tester.pumpAndSettle();
    final button = find.text('Plan changes unavailable');
    expect(button, findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(billing.upgradeCalls, 0);
    expect(find.textContaining('Demo activation is disabled'), findsOneWidget);
  });

  testWidgets('credit history shows server entries with balances', (
    tester,
  ) async {
    final billing = FakeBillingRepository(
      transactions: [
        testCreditTransaction(
          id: 'charge',
          kind: 'generation_charge',
          amount: -5,
          balanceAfter: 15,
          description: 'Thumbnail generation (5 credits)',
          createdAt: DateTime(2026, 12, 10, 12),
        ),
        testCreditTransaction(
          id: 'welcome',
          kind: 'welcome',
          amount: 20,
          balanceAfter: 20,
          createdAt: DateTime(2026, 12, 1, 9),
        ),
      ],
    );
    await openOverviewFromHome(tester, billing);

    await tester.tap(find.text('Credit history').last);
    await tester.pumpAndSettle();

    expect(find.text('Generation'), findsOneWidget);
    expect(find.text('Welcome credits'), findsOneWidget);
    expect(find.text('−5'), findsOneWidget);
    expect(find.text('+20'), findsOneWidget);
    expect(find.text('Balance 15'), findsOneWidget);
    expect(find.text('Balance 20'), findsOneWidget);
  });

  testWidgets('purchase screen is a catalogue preview with no buy action', (
    tester,
  ) async {
    final billing = FakeBillingRepository(
      packs: [
        testCreditPack(credits: 20),
        testCreditPack(
          id: 'pack-large',
          displayName: 'Large pack',
          credits: 60,
        ),
      ],
    );
    await openOverviewFromHome(tester, billing);

    await tester.tap(find.text('Buy credits'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Credit purchases are not available'),
      findsOneWidget,
    );
    expect(find.text('20 credits'), findsOneWidget);
    expect(find.text('60 credits'), findsOneWidget);
    expect(find.text('Price to be announced'), findsNWidgets(2));
    final buttons = tester
        .widgetList<FilledButton>(find.byType(FilledButton))
        .toList();
    expect(buttons, isNotEmpty);
    expect(buttons.every((button) => button.onPressed == null), isTrue);
  });

  testWidgets('summary failure offers a real retry', (tester) async {
    useLargeSurface(tester);
    final billing = FakeBillingRepository()
      ..failNextSummary = const BillingFailure(
        BillingFailureCode.network,
        'No connection to the billing service.',
      );
    await tester.pumpWidget(
      directApp(home: const BillingOverviewScreen(), billing: billing),
    );
    await tester.pumpAndSettle();

    expect(find.text('Plan and credits could not load'), findsOneWidget);
    expect(find.text('No connection to the billing service.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Credit balance'), findsOneWidget);
    expect(billing.summaryCalls, 2);
  });

  testWidgets('signed-out users see a safe sign-in message', (tester) async {
    useLargeSurface(tester);
    await tester.pumpWidget(
      directApp(
        home: const BillingOverviewScreen(),
        billing: FakeBillingRepository(),
        auth: FakeAuthService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Plan and credits could not load'), findsOneWidget);
    expect(find.textContaining('Sign in again'), findsOneWidget);
  });

  testWidgets('purchase screen renders empty catalogue honestly', (
    tester,
  ) async {
    useLargeSurface(tester);
    final billing = FakeBillingRepository(packs: const []);
    await tester.pumpWidget(
      directApp(home: const PurchaseCreditsScreen(), billing: billing),
    );
    await tester.pumpAndSettle();
    expect(find.text('No packs configured'), findsOneWidget);
  });
}
