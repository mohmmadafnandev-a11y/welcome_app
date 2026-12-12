import 'package:flutter_test/flutter_test.dart';
import 'package:functions_client/functions_client.dart';
import 'package:stillcraft/features/billing/data/billing_failures.dart';
import 'package:stillcraft/features/generation/data/generation_failures.dart';

import '../support/fakes.dart';

FunctionException _functionError(int status, Map<String, dynamic> body) {
  return FunctionException(status: status, details: {'error': body});
}

void main() {
  group('BillingFailure mapping', () {
    test('insufficient credits stays actionable', () {
      final failure = BillingFailure.fromFunction(
        _functionError(402, {'code': 'insufficient_credits', 'message': ''}),
      );
      expect(failure.code, BillingFailureCode.insufficientCredits);
      expect(failure.message, contains('View plans'));
      expect(failure.retryable, isTrue);
    });

    test('server demo disablement is not retryable', () {
      final failure = BillingFailure.fromFunction(
        _functionError(403, {'code': 'capability_unavailable', 'message': ''}),
      );
      expect(failure.code, BillingFailureCode.demoDisabled);
      expect(failure.retryable, isFalse);
    });

    test('transport and auth failures are separated', () {
      expect(
        BillingFailure.fromFunction(FunctionException(status: 0)).code,
        BillingFailureCode.network,
      );
      expect(
        BillingFailure.fromFunction(
          _functionError(401, {'code': 'unauthorized', 'message': 'Sign in'}),
        ).code,
        BillingFailureCode.unauthorized,
      );
    });

    test('unknown codes fall back to a safe message', () {
      final failure = BillingFailure.fromFunction(
        _functionError(500, {'code': 'mystery'}),
      );
      expect(failure.code, BillingFailureCode.unknown);
      expect(failure.message, contains('could not be updated'));
    });

    test('plain errors still produce readable text', () {
      expect(
        billingErrorMessage(StateError('boom')),
        contains('could not be loaded'),
      );
      expect(
        billingErrorMessage(
          const BillingFailure(BillingFailureCode.validation, 'Bad plan'),
        ),
        'Bad plan',
      );
    });
  });

  group('generation credit failures', () {
    test('generation worker 402 is reported as insufficient credits', () {
      final failure = GenerationFailure.fromFunction(
        _functionError(402, {'code': 'insufficient_credits', 'message': ''}),
      );
      expect(failure.code, GenerationFailureCode.insufficientCredits);
      expect(failure.message, contains('View plans'));
    });

    test('generation worker code wins over the HTTP status', () {
      final failure = GenerationFailure.fromFunction(
        _functionError(402, {
          'code': 'insufficient_credits',
          'message': 'Not enough credits for 3 variations.',
        }),
      );
      expect(failure.message, 'Not enough credits for 3 variations.');
    });
  });

  group('FakeBillingRepository', () {
    test(
      'activation updates the plan without inventing an allowance',
      () async {
        final billing = FakeBillingRepository();
        final before = await billing.fetchSummary();
        expect(before.plan.id, 'free');
        expect(before.account.balance, 20);

        final after = await billing.upgradeDemo('starter');
        expect(after.plan.id, 'starter');
        expect(after.account.balance, 20);
        expect(after.account.planRenewsAt, isNotNull);
        expect(billing.upgradedPlanIds, ['starter']);

        final catalogue = await billing.fetchPlans();
        expect(catalogue.currentPlanId, 'starter');
      },
    );

    test(
      'activation grants a configured allowance exactly once per call',
      () async {
        final billing = FakeBillingRepository(
          plans: [
            testBillingPlan(
              id: 'pro',
              creditAllowance: 100,
              welcomeCredits: 0,
              billingInterval: 'monthly',
            ),
          ],
        );
        final after = await billing.upgradeDemo('pro');
        expect(after.account.balance, 120);
        expect(billing.transactions.first.kind, 'plan_allocation');
        expect(billing.transactions.first.amount, 100);
      },
    );

    test('a disabled demo server refuses activation', () async {
      final billing = FakeBillingRepository(demoMode: false);
      await expectLater(
        billing.upgradeDemo('starter'),
        throwsA(
          isA<BillingFailure>().having(
            (failure) => failure.code,
            'code',
            BillingFailureCode.demoDisabled,
          ),
        ),
      );
    });

    test('history is newest first and packs are never purchasable', () async {
      final billing = FakeBillingRepository(
        transactions: [
          testCreditTransaction(id: 'older', createdAt: DateTime(2026, 12, 1)),
          testCreditTransaction(
            id: 'newer',
            kind: 'generation_charge',
            amount: -5,
            balanceAfter: 15,
            createdAt: DateTime(2026, 12, 10),
          ),
        ],
      );
      final history = await billing.fetchHistory();
      expect(history.first.id, 'newer');
      expect(history.last.id, 'older');

      final packs = await billing.fetchPacks();
      expect(packs.purchasesAvailable, isFalse);
      expect(packs.packs.single.isAvailable, isFalse);
    });
  });
}
