import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/theme/app_theme.dart';
import 'package:stillcraft/features/billing/application/billing_providers.dart';
import 'package:stillcraft/features/billing/presentation/billing_overview_screen.dart';
import 'package:stillcraft/features/billing/presentation/credit_history_screen.dart';
import 'package:stillcraft/features/billing/presentation/plan_details_screen.dart';
import 'package:stillcraft/features/billing/presentation/plans_screen.dart';
import 'package:stillcraft/features/billing/presentation/purchase_credits_screen.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';
import 'package:stillcraft/services/profile/profile_providers.dart';

import '../support/fakes.dart';

const _widths = [320.0, 360.0, 393.0, 430.0, 900.0];

Widget _app({
  required Widget home,
  required Brightness brightness,
  required FakeBillingRepository billing,
}) {
  return ProviderScope(
    overrides: [
      appEnvironmentProvider.overrideWithValue(testEnvironment()),
      authServiceProvider.overrideWithValue(FakeAuthService(user: testUser())),
      profileServiceProvider.overrideWithValue(
        FakeProfileService(profiles: [testProfile()]),
      ),
      billingRepositoryProvider.overrideWithValue(billing),
    ],
    child: MaterialApp(theme: scTheme(brightness), home: home),
  );
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('billing screens survive ${brightness.name} at 1.3x text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final screens = <String, Widget>{
        'overview': const BillingOverviewScreen(),
        'plans': const PlansScreen(),
        'plan details': const PlanDetailsScreen(planId: 'starter'),
        'history': const CreditHistoryScreen(),
        'packs': const PurchaseCreditsScreen(),
      };

      for (final width in _widths) {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = Size(width, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final entry in screens.entries) {
          await tester.pumpWidget(
            _app(
              home: entry.value,
              brightness: brightness,
              billing: FakeBillingRepository(),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '${entry.key} at ${width.toInt()}dp',
          );
        }
      }
    });
  }
}
