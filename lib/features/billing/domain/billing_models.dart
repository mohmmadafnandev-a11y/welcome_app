import 'package:flutter/foundation.dart';

int _int(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  final parsed = int.tryParse('${value ?? ''}');
  return parsed ?? fallback;
}

int? _nullableInt(Object? value) {
  if (value == null || value == '') return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value');
}

String? _nullableString(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

DateTime? _date(Object? value) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) return null;
  return DateTime.tryParse(text)?.toLocal();
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<String> _strings(Object? value) {
  if (value is! List) return const [];
  return value
      .map((item) => item.toString())
      .where((item) => item.trim().isNotEmpty)
      .toList(growable: false);
}

/// A configurable plan. A null [creditAllowance] means the monthly quantity is
/// still undecided; screens must not invent a number.
@immutable
class BillingPlan {
  const BillingPlan({
    required this.id,
    required this.displayName,
    required this.description,
    required this.creditAllowance,
    required this.welcomeCredits,
    required this.billingInterval,
    required this.features,
    required this.entitlements,
    required this.isActive,
    required this.sortOrder,
    required this.priceCents,
    required this.currency,
  });

  final String id;
  final String displayName;
  final String description;
  final int? creditAllowance;
  final int welcomeCredits;
  final String billingInterval;
  final List<String> features;
  final Map<String, dynamic> entitlements;
  final bool isActive;
  final int sortOrder;
  final int? priceCents;
  final String? currency;

  bool get isFree => id == 'free';
  bool get allowanceUndecided => creditAllowance == null;
  bool get hasPrice => priceCents != null && (currency ?? '').isNotEmpty;

  String get allowanceLabel {
    final allowance = creditAllowance;
    if (allowance != null) {
      return allowance == 1
          ? '1 credit per month'
          : '$allowance credits per month';
    }
    if (welcomeCredits > 0) {
      return welcomeCredits == 1
          ? '1 welcome credit'
          : '$welcomeCredits welcome credits';
    }
    return 'Monthly allowance to be announced';
  }

  String get intervalLabel {
    switch (billingInterval) {
      case 'monthly':
        return 'Monthly';
      case 'yearly':
        return 'Yearly';
      default:
        return 'No renewal';
    }
  }

  factory BillingPlan.fromMap(Map<String, dynamic> map) {
    return BillingPlan(
      id: (map['id'] as String?) ?? '',
      displayName: (map['displayName'] as String?) ?? 'Plan',
      description: (map['description'] as String?) ?? '',
      creditAllowance: _nullableInt(map['creditAllowance']),
      welcomeCredits: _int(map['welcomeCredits']),
      billingInterval: (map['billingInterval'] as String?) ?? 'monthly',
      features: _strings(map['features']),
      entitlements: _map(map['entitlements']),
      isActive: map['isActive'] != false,
      sortOrder: _int(map['sortOrder']),
      priceCents: _nullableInt(map['priceCents']),
      currency: _nullableString(map['currency']),
    );
  }
}

@immutable
class CreditAccount {
  const CreditAccount({
    required this.uid,
    required this.planId,
    required this.balance,
    required this.planStartedAt,
    required this.planRenewsAt,
    required this.welcomeGrantedAt,
    required this.updatedAt,
  });

  final String uid;
  final String planId;
  final int balance;
  final DateTime? planStartedAt;
  final DateTime? planRenewsAt;
  final DateTime? welcomeGrantedAt;
  final DateTime? updatedAt;

  factory CreditAccount.fromMap(Map<String, dynamic> map) {
    return CreditAccount(
      uid: (map['uid'] as String?) ?? '',
      planId: (map['planId'] as String?) ?? 'free',
      balance: _int(map['balance']),
      planStartedAt: _date(map['planStartedAt']),
      planRenewsAt: _date(map['planRenewsAt']),
      welcomeGrantedAt: _date(map['welcomeGrantedAt']),
      updatedAt: _date(map['updatedAt']),
    );
  }
}

@immutable
class CreditUsage {
  const CreditUsage({
    required this.chargedCredits,
    required this.refundedCredits,
    required this.generations,
  });

  final int chargedCredits;
  final int refundedCredits;
  final int generations;

  int get netCredits => (chargedCredits - refundedCredits).clamp(0, 1 << 30);

  factory CreditUsage.fromMap(Map<String, dynamic> map) {
    return CreditUsage(
      chargedCredits: _int(map['chargedCredits']),
      refundedCredits: _int(map['refundedCredits']),
      generations: _int(map['generations']),
    );
  }
}

@immutable
class BillingSummary {
  const BillingSummary({
    required this.account,
    required this.plan,
    required this.usage,
    required this.generationCreditCost,
    required this.editCreditCost,
    required this.demoMode,
    required this.creditExpiryDays,
  });

  final CreditAccount account;
  final BillingPlan plan;
  final CreditUsage usage;
  final int generationCreditCost;
  final int editCreditCost;
  final bool demoMode;
  final int? creditExpiryDays;

  bool canAfford(int credits) => account.balance >= credits;

  factory BillingSummary.fromMap(Map<String, dynamic> map) {
    return BillingSummary(
      account: CreditAccount.fromMap(_map(map['account'])),
      plan: BillingPlan.fromMap(_map(map['plan'])),
      usage: CreditUsage.fromMap(_map(map['usage'])),
      generationCreditCost: _int(
        map['generationCreditCost'],
        5,
      ).clamp(0, 100000),
      editCreditCost: _int(map['editCreditCost'], 5).clamp(0, 100000),
      demoMode: map['demoMode'] == true,
      creditExpiryDays: _nullableInt(map['creditExpiryDays']),
    );
  }
}

@immutable
class PlanCatalogue {
  const PlanCatalogue({
    required this.currentPlanId,
    required this.balance,
    required this.plans,
    required this.generationCreditCost,
    required this.editCreditCost,
    required this.demoMode,
  });

  final String currentPlanId;
  final int balance;
  final List<BillingPlan> plans;
  final int generationCreditCost;
  final int editCreditCost;
  final bool demoMode;

  factory PlanCatalogue.fromMap(Map<String, dynamic> map) {
    final plans = map['plans'];
    return PlanCatalogue(
      currentPlanId: (map['currentPlanId'] as String?) ?? 'free',
      balance: _int(map['balance']),
      plans: plans is List
          ? plans
                .whereType<Map>()
                .map(
                  (row) => BillingPlan.fromMap(Map<String, dynamic>.from(row)),
                )
                .toList(growable: false)
          : const [],
      generationCreditCost: _int(
        map['generationCreditCost'],
        5,
      ).clamp(0, 100000),
      editCreditCost: _int(map['editCreditCost'], 5).clamp(0, 100000),
      demoMode: map['demoMode'] == true,
    );
  }
}

@immutable
class CreditTransaction {
  const CreditTransaction({
    required this.id,
    required this.kind,
    required this.amount,
    required this.balanceAfter,
    required this.description,
    required this.referenceType,
    required this.referenceId,
    required this.expiresAt,
    required this.createdAt,
  });

  final String id;
  final String kind;
  final int amount;
  final int balanceAfter;
  final String description;
  final String? referenceType;
  final String? referenceId;
  final DateTime? expiresAt;
  final DateTime createdAt;

  bool get isCredit => amount > 0;
  String get amountLabel => '${amount > 0 ? '+' : '−'}${amount.abs()}';

  String get kindLabel {
    switch (kind) {
      case 'welcome':
        return 'Welcome credits';
      case 'plan_allocation':
        return 'Plan allocation';
      case 'generation_charge':
        return 'Generation';
      case 'generation_refund':
        return 'Refund';
      case 'purchase':
        return 'Credit purchase';
      case 'adjustment':
        return 'Adjustment';
      case 'expiry':
        return 'Expired credits';
      case 'reversal':
        return 'Reversal';
      default:
        return 'Credit activity';
    }
  }

  factory CreditTransaction.fromMap(Map<String, dynamic> map) {
    return CreditTransaction(
      id: (map['id'] as String?) ?? '',
      kind: (map['kind'] as String?) ?? 'adjustment',
      amount: _int(map['amount']),
      balanceAfter: _int(map['balanceAfter']),
      description: (map['description'] as String?) ?? '',
      referenceType: _nullableString(map['referenceType']),
      referenceId: _nullableString(map['referenceId']),
      expiresAt: _date(map['expiresAt']),
      createdAt: _date(map['createdAt']) ?? DateTime.now(),
    );
  }
}

@immutable
class CreditPack {
  const CreditPack({
    required this.id,
    required this.displayName,
    required this.description,
    required this.credits,
    required this.priceCents,
    required this.currency,
    required this.isAvailable,
  });

  final String id;
  final String displayName;
  final String description;
  final int credits;
  final int? priceCents;
  final String? currency;
  final bool isAvailable;

  String get priceLabel {
    final cents = priceCents;
    final code = currency;
    if (cents == null || code == null || code.trim().isEmpty) {
      return 'Price to be announced';
    }
    return '${code.toUpperCase()} ${(cents / 100).toStringAsFixed(2)}';
  }

  factory CreditPack.fromMap(Map<String, dynamic> map) {
    return CreditPack(
      id: (map['id'] as String?) ?? '',
      displayName: (map['displayName'] as String?) ?? 'Credit pack',
      description: (map['description'] as String?) ?? '',
      credits: _int(map['credits']),
      priceCents: _nullableInt(map['priceCents']),
      currency: _nullableString(map['currency']),
      isAvailable: map['isAvailable'] == true,
    );
  }
}

@immutable
class CreditPackCatalogue {
  const CreditPackCatalogue({
    required this.packs,
    required this.purchasesAvailable,
  });

  final List<CreditPack> packs;
  final bool purchasesAvailable;

  factory CreditPackCatalogue.fromMap(Map<String, dynamic> map) {
    final packs = map['packs'];
    return CreditPackCatalogue(
      packs: packs is List
          ? packs
                .whereType<Map>()
                .map(
                  (row) => CreditPack.fromMap(Map<String, dynamic>.from(row)),
                )
                .toList(growable: false)
          : const [],
      purchasesAvailable: map['purchasesAvailable'] == true,
    );
  }
}
