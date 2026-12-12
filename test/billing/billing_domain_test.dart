import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/features/billing/domain/billing_models.dart';

void main() {
  group('BillingPlan', () {
    test('a null allowance is surfaced as undecided, not as zero', () {
      final plan = BillingPlan.fromMap({
        'id': 'starter',
        'displayName': 'Starter',
        'description': 'Regular creators',
        'creditAllowance': null,
        'welcomeCredits': 0,
        'billingInterval': 'monthly',
        'features': ['Higher allowance (to be announced)'],
        'entitlements': {},
        'isActive': true,
        'sortOrder': 10,
      });

      expect(plan.allowanceUndecided, isTrue);
      expect(plan.allowanceLabel, 'Monthly allowance to be announced');
      expect(plan.hasPrice, isFalse);
      expect(plan.intervalLabel, 'Monthly');
    });

    test(
      'a welcome allocation is shown honestly when no monthly value exists',
      () {
        final plan = BillingPlan.fromMap({
          'id': 'free',
          'displayName': 'Free',
          'creditAllowance': null,
          'welcomeCredits': 20,
          'billingInterval': 'none',
        });

        expect(plan.allowanceLabel, '20 welcome credits');
        expect(plan.intervalLabel, 'No renewal');
        expect(plan.isFree, isTrue);
      },
    );

    test('a configured price is exposed without inventing one', () {
      final plan = BillingPlan.fromMap({
        'id': 'pro',
        'displayName': 'Pro',
        'creditAllowance': 100,
        'welcomeCredits': 0,
        'billingInterval': 'monthly',
        'priceCents': 900,
        'currency': 'usd',
      });

      expect(plan.hasPrice, isTrue);
      expect(plan.allowanceLabel, '100 credits per month');
    });

    test('malformed arrays and maps fall back safely', () {
      final plan = BillingPlan.fromMap({
        'id': 'free',
        'features': 'not a list',
        'entitlements': 'not a map',
      });

      expect(plan.features, isEmpty);
      expect(plan.entitlements, isEmpty);
      expect(plan.displayName, 'Plan');
    });
  });

  group('BillingSummary', () {
    test('parses the server payload and clamps untrusted values', () {
      final summary = BillingSummary.fromMap({
        'account': {
          'uid': 'firebase-uid-1',
          'planId': 'starter',
          'balance': '7',
          'planStartedAt': '2026-12-01T09:00:00Z',
        },
        'plan': {'id': 'starter', 'displayName': 'Starter'},
        'usage': {'chargedCredits': 25, 'refundedCredits': 5, 'generations': 5},
        'generationCreditCost': -3,
        'editCreditCost': null,
        'demoMode': true,
      });

      expect(summary.account.balance, 7);
      expect(summary.plan.id, 'starter');
      expect(summary.usage.netCredits, 20);
      expect(summary.generationCreditCost, 0);
      expect(summary.editCreditCost, 5);
      expect(summary.demoMode, isTrue);
      expect(summary.canAfford(7), isTrue);
      expect(summary.canAfford(8), isFalse);
    });

    test('missing sections never throw', () {
      final summary = BillingSummary.fromMap(const {});
      expect(summary.account.planId, 'free');
      expect(summary.account.balance, 0);
      expect(summary.plan.displayName, 'Plan');
      expect(summary.demoMode, isFalse);
    });
  });

  group('CreditTransaction', () {
    test('amount labels use a real minus sign and credit kinds are named', () {
      final charge = CreditTransaction.fromMap({
        'id': 't1',
        'kind': 'generation_charge',
        'amount': -5,
        'balanceAfter': 15,
        'createdAt': '2026-12-01T09:00:00Z',
      });
      final refund = CreditTransaction.fromMap({
        'id': 't2',
        'kind': 'generation_refund',
        'amount': 5,
        'balanceAfter': 20,
        'createdAt': '2026-12-01T09:00:00Z',
      });

      expect(charge.isCredit, isFalse);
      expect(charge.amountLabel, '−5');
      expect(charge.kindLabel, 'Generation');
      expect(refund.isCredit, isTrue);
      expect(refund.amountLabel, '+5');
      expect(refund.kindLabel, 'Refund');
    });

    test('unknown kinds and bad dates still render', () {
      final transaction = CreditTransaction.fromMap({
        'kind': 'mystery',
        'amount': 1,
        'createdAt': 'not-a-date',
      });
      expect(transaction.kindLabel, 'Credit activity');
      expect(transaction.createdAt, isA<DateTime>());
    });
  });

  group('CreditPack', () {
    test('unpriced packs say so instead of showing a fake amount', () {
      final pack = CreditPack.fromMap({
        'id': 'small',
        'displayName': 'Small',
        'credits': 20,
        'isAvailable': false,
      });
      expect(pack.priceLabel, 'Price to be announced');
      expect(pack.isAvailable, isFalse);
    });

    test('a configured pack formats its price', () {
      final pack = CreditPack.fromMap({
        'id': 'small',
        'credits': 20,
        'priceCents': 450,
        'currency': 'usd',
        'isAvailable': true,
      });
      expect(pack.priceLabel, 'USD 4.50');
    });

    test('catalogue defaults to purchases unavailable', () {
      final catalogue = CreditPackCatalogue.fromMap({
        'packs': [
          {'id': 'small', 'credits': 20},
        ],
      });
      expect(catalogue.packs, hasLength(1));
      expect(catalogue.purchasesAvailable, isFalse);
    });
  });
}
