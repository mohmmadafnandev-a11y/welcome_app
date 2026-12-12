import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/billing_models.dart';
import 'billing_failures.dart';

/// Server-owned plan and credit catalogue. The client never computes a balance
/// or trusts a plan/credit value sent to the server.
abstract class BillingRepository {
  Future<BillingSummary> fetchSummary();

  Future<PlanCatalogue> fetchPlans();

  Future<BillingSummary> upgradeDemo(String planId);

  Future<List<CreditTransaction>> fetchHistory({
    int limit = 30,
    int offset = 0,
  });

  Future<CreditPackCatalogue> fetchPacks();
}

class SupabaseBillingRepository implements BillingRepository {
  const SupabaseBillingRepository();

  static final BillingFailure _notConfigured = const BillingFailure(
    BillingFailureCode.notConfigured,
    'Plan and credits are not configured for this build.',
  );

  Map<String, dynamic> _decode(Object? data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    return const {};
  }

  Future<Map<String, dynamic>> _invoke(Map<String, Object?> body) async {
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'billing-worker',
        body: body,
      );
      return _decode(response.data);
    } on FunctionException catch (error) {
      throw BillingFailure.fromFunction(error);
    } on BillingFailure {
      rethrow;
    } catch (error) {
      throw const BillingFailure(
        BillingFailureCode.network,
        'No connection to the billing service. Check your network and retry.',
      );
    }
  }

  @override
  Future<BillingSummary> fetchSummary() async {
    final data = await _invoke({'action': 'summary'});
    if (data.isEmpty) throw _notConfigured;
    return BillingSummary.fromMap(data);
  }

  @override
  Future<PlanCatalogue> fetchPlans() async {
    final data = await _invoke({'action': 'plans'});
    if (data.isEmpty) throw _notConfigured;
    return PlanCatalogue.fromMap(data);
  }

  @override
  Future<BillingSummary> upgradeDemo(String planId) async {
    final data = await _invoke({'action': 'upgrade', 'planId': planId});
    if (data.isEmpty) throw _notConfigured;
    return BillingSummary.fromMap(data);
  }

  @override
  Future<List<CreditTransaction>> fetchHistory({
    int limit = 30,
    int offset = 0,
  }) async {
    final data = await _invoke({
      'action': 'history',
      'limit': limit,
      'offset': offset,
    });
    final transactions = data['transactions'];
    if (transactions is! List) return const [];
    return transactions
        .whereType<Map>()
        .map((row) => CreditTransaction.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  @override
  Future<CreditPackCatalogue> fetchPacks() async {
    final data = await _invoke({'action': 'packs'});
    return CreditPackCatalogue.fromMap(data);
  }
}

class UnavailableBillingRepository implements BillingRepository {
  const UnavailableBillingRepository();

  static const BillingFailure _failure = BillingFailure(
    BillingFailureCode.notConfigured,
    'Plan and credits are not configured for this build.',
  );

  @override
  Future<BillingSummary> fetchSummary() async => throw _failure;

  @override
  Future<PlanCatalogue> fetchPlans() async => throw _failure;

  @override
  Future<BillingSummary> upgradeDemo(String planId) async => throw _failure;

  @override
  Future<List<CreditTransaction>> fetchHistory({
    int limit = 30,
    int offset = 0,
  }) async => throw _failure;

  @override
  Future<CreditPackCatalogue> fetchPacks() async => throw _failure;
}
