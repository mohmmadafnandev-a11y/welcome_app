import 'package:flutter/material.dart';

import '../../../../core/glass/glass_sheet.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../domain/billing_models.dart';

/// Demo activation confirmation. It never says "buy" or "pay": no payment is
/// processed and the sheet states that plainly.
Future<bool> showDemoUpgradeSheet({
  required BuildContext context,
  required BillingPlan plan,
  required int currentBalance,
  required int generationCreditCost,
}) async {
  final result = await showScGlassSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SingleChildScrollView(
      child: _DemoUpgradeSheet(
        plan: plan,
        currentBalance: currentBalance,
        generationCreditCost: generationCreditCost,
      ),
    ),
  );
  return result == true;
}

class _DemoUpgradeSheet extends StatelessWidget {
  const _DemoUpgradeSheet({
    required this.plan,
    required this.currentBalance,
    required this.generationCreditCost,
  });

  final BillingPlan plan;
  final int currentBalance;
  final int generationCreditCost;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Activate ${plan.displayName} (demo)',
                style: theme.textTheme.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'This is a demo activation for testing. No payment is processed, no '
          'card is requested and no subscription is created with a payment '
          'provider.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _Row(label: 'Plan', value: plan.displayName),
        const SizedBox(height: 6),
        _Row(
          label: 'Monthly credits',
          value: plan.creditAllowance == null
              ? 'To be announced'
              : '${plan.creditAllowance}',
        ),
        const SizedBox(height: 6),
        _Row(label: 'Current balance', value: '$currentBalance credits'),
        const SizedBox(height: 6),
        _Row(
          label: 'Generation cost',
          value: '$generationCreditCost credits per variation',
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Text(
            'Demo plans may grant credits once per plan per calendar month. '
            'Real purchases are enabled only after a server-verified payment.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ScPrimaryButton(
          label: 'Activate demo plan',
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: 8),
        ScSecondaryButton(
          label: 'Cancel',
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
