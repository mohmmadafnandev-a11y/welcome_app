import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../domain/billing_models.dart';

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Deterministic, locale-free date label so tests and screens agree.
String billingDateLabel(DateTime? date) {
  if (date == null) return '—';
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year} ${_months[local.month - 1]} $day';
}

String billingDateTimeLabel(DateTime? date) {
  if (date == null) return '—';
  final local = date.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${billingDateLabel(local)} · $hour:$minute';
}

class ScDemoBadge extends StatelessWidget {
  const ScDemoBadge({super.key, this.label = 'Demo mode'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: colors.onSurfaceVariant),
      ),
    );
  }
}

/// Shows the server-reported balance and current plan. The number is never
/// calculated locally: it comes from the billing worker.
class CreditBalanceCard extends StatelessWidget {
  const CreditBalanceCard({
    super.key,
    required this.summary,
    this.onViewPlans,
    this.onViewHistory,
  });

  final BillingSummary summary;
  final VoidCallback? onViewPlans;
  final VoidCallback? onViewHistory;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.allLg,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Credit balance',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              if (summary.demoMode) const ScDemoBadge(),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${summary.account.balance}',
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            summary.account.balance == 1
                ? 'credit available'
                : 'credits available',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Meta(label: 'Plan', value: summary.plan.displayName),
              _Meta(
                label: 'Used this period',
                value: '${summary.usage.netCredits} credits',
              ),
              _Meta(
                label: 'Generation cost',
                value: '${summary.generationCreditCost} credits',
              ),
              _Meta(
                label: summary.account.planRenewsAt == null
                    ? 'Plan period'
                    : 'Renews',
                value: summary.account.planRenewsAt == null
                    ? summary.plan.intervalLabel
                    : billingDateLabel(summary.account.planRenewsAt),
              ),
            ],
          ),
          if (onViewPlans != null || onViewHistory != null) ...[
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onViewPlans != null)
                  _InlineLink(label: 'View plans', onTap: onViewPlans!),
                if (onViewHistory != null)
                  _InlineLink(label: 'Credit history', onTap: onViewHistory!),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceLow,
        borderRadius: AppRadii.allSm,
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _InlineLink extends StatelessWidget {
  const _InlineLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: colors.onSurface,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(label),
    );
  }
}

class PlanTile extends StatelessWidget {
  const PlanTile({
    super.key,
    required this.plan,
    required this.isCurrent,
    this.onTap,
    this.onActivate,
    this.activationLabel = 'View plan',
  });

  final BillingPlan plan;
  final bool isCurrent;
  final VoidCallback? onTap;
  final VoidCallback? onActivate;
  final String activationLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.allMd,
        border: Border.all(
          color: isCurrent
              ? colors.onSurface.withValues(alpha: 0.55)
              : colors.outlineVariant.withValues(alpha: 0.5),
          width: isCurrent ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        plan.displayName,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    if (isCurrent)
                      _Pill(
                        label: 'Current plan',
                        background: colors.surfaceHigh,
                      ),
                  ],
                ),
                if (plan.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    plan.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(plan.allowanceLabel, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 2),
                Text(
                  plan.hasPrice
                      ? '${plan.currency!.toUpperCase()} '
                            '${(plan.priceCents! / 100).toStringAsFixed(2)}'
                      : 'Pricing to be announced',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (plan.features.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (final feature in plan.features.take(2))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check,
                            size: 15,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              feature,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                if (onActivate != null) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: onActivate,
                      style: TextButton.styleFrom(
                        foregroundColor: colors.onSurface,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(activationLabel),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.background});

  final String label;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}
