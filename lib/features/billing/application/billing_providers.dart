import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/auth/auth_providers.dart';
import '../data/billing_failures.dart';
import '../data/billing_repository.dart';
import '../domain/billing_models.dart';

/// Server-owned plan and credit data. The client never writes a balance.
final billingRepositoryProvider = Provider<BillingRepository>((ref) {
  final environment = ref.watch(appEnvironmentProvider);
  if (!environment.ready) return const UnavailableBillingRepository();
  return const SupabaseBillingRepository();
});

Duration? _noAutomaticRetry(int retryCount, Object error) => null;

final billingSummaryProvider = FutureProvider.autoDispose<BillingSummary>((
  ref,
) async {
  final user = await ref.watch(authStateProvider.future);
  if (user == null) {
    throw const BillingFailure(
      BillingFailureCode.unauthorized,
      'Sign in again to manage your plan.',
    );
  }
  return ref.watch(billingRepositoryProvider).fetchSummary();
}, retry: _noAutomaticRetry);

final planCatalogueProvider = FutureProvider.autoDispose<PlanCatalogue>((
  ref,
) async {
  final user = await ref.watch(authStateProvider.future);
  if (user == null) {
    throw const BillingFailure(
      BillingFailureCode.unauthorized,
      'Sign in again to manage your plan.',
    );
  }
  return ref.watch(billingRepositoryProvider).fetchPlans();
}, retry: _noAutomaticRetry);

final creditHistoryProvider =
    FutureProvider.autoDispose<List<CreditTransaction>>((ref) async {
      final user = await ref.watch(authStateProvider.future);
      if (user == null) {
        throw const BillingFailure(
          BillingFailureCode.unauthorized,
          'Sign in again to view your credit history.',
        );
      }
      return ref.watch(billingRepositoryProvider).fetchHistory(limit: 50);
    }, retry: _noAutomaticRetry);

final creditPacksProvider = FutureProvider.autoDispose<CreditPackCatalogue>((
  ref,
) async {
  final user = await ref.watch(authStateProvider.future);
  if (user == null) {
    throw const BillingFailure(
      BillingFailureCode.unauthorized,
      'Sign in again to view credit packs.',
    );
  }
  return ref.watch(billingRepositoryProvider).fetchPacks();
}, retry: _noAutomaticRetry);

class BillingActions {
  BillingActions(this._ref);

  final Ref _ref;

  BillingRepository get _repository => _ref.read(billingRepositoryProvider);

  /// Demo activation only. It never represents or simulates a payment.
  Future<BillingSummary> upgradeDemo(String planId) async {
    final summary = await _repository.upgradeDemo(planId);
    _refresh();
    return summary;
  }

  void refresh() => _refresh();

  void _refresh() {
    _ref.invalidate(billingSummaryProvider);
    _ref.invalidate(planCatalogueProvider);
    _ref.invalidate(creditHistoryProvider);
  }
}

final billingActionsProvider = Provider<BillingActions>(
  (ref) => BillingActions(ref),
);
