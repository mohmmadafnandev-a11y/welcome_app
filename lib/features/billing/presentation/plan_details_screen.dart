import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/motion/sc_content_switcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/feedback/sc_toast.dart';
import '../../../core/widgets/layout/sc_page.dart';
import '../../../core/widgets/layout/sc_top_bar.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../../core/widgets/states/sc_loading_skeleton.dart';
import '../application/billing_providers.dart';
import '../data/billing_failures.dart';
import '../domain/billing_models.dart';
import 'widgets/billing_widgets.dart';
import 'widgets/demo_upgrade_sheet.dart';

class PlanDetailsScreen extends ConsumerStatefulWidget {
  const PlanDetailsScreen({super.key, required this.planId});

  final String planId;

  @override
  ConsumerState<PlanDetailsScreen> createState() => _PlanDetailsScreenState();
}

class _PlanDetailsScreenState extends ConsumerState<PlanDetailsScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final catalogue = ref.watch(planCatalogueProvider);

    return Scaffold(
      body: ScResponsivePage(
        topPadding: 4,
        children: [
          const ScTopBar(title: 'Plan details'),
          const SizedBox(height: 12),
          ScContentSwitcher(
            child: catalogue.when(
              loading: () => const Padding(
                key: ValueKey('plan-loading'),
                padding: EdgeInsets.symmetric(vertical: 12),
                child: ScLoadingSkeleton(rows: 3, rowHeight: 96),
              ),
              error: (error, stackTrace) => ScErrorState(
                key: const ValueKey('plan-error'),
                title: 'Plan could not load',
                message: billingErrorMessage(error),
                onRetry: () => ref.invalidate(planCatalogueProvider),
              ),
              data: (value) {
                BillingPlan? plan;
                for (final item in value.plans) {
                  if (item.id == widget.planId) {
                    plan = item;
                    break;
                  }
                }
                if (plan == null) {
                  return const ScEmptyState(
                    key: ValueKey('plan-empty'),
                    icon: Icons.workspace_premium_outlined,
                    title: 'Plan unavailable',
                    message: 'This plan is no longer offered.',
                  );
                }
                return KeyedSubtree(
                  key: const ValueKey('plan-content'),
                  child: _body(context, value, plan),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    PlanCatalogue catalogue,
    BillingPlan plan,
  ) {
    final theme = Theme.of(context);
    final colors = context.scColors;
    final isCurrent = plan.id == catalogue.currentPlanId;
    final canActivate = catalogue.demoMode && !isCurrent && !_busy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                plan.displayName,
                style: theme.textTheme.headlineMedium,
              ),
            ),
            if (catalogue.demoMode) const ScDemoBadge(),
          ],
        ),
        if (plan.description.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            plan.description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadii.allLg,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Detail(label: 'Monthly credits', value: plan.allowanceLabel),
              const SizedBox(height: 8),
              _Detail(label: 'Billing interval', value: plan.intervalLabel),
              const SizedBox(height: 8),
              _Detail(
                label: 'Price',
                value: plan.hasPrice
                    ? '${plan.currency!.toUpperCase()} '
                          '${(plan.priceCents! / 100).toStringAsFixed(2)}'
                    : 'To be announced',
              ),
              const SizedBox(height: 8),
              _Detail(
                label: 'Welcome credits',
                value: plan.welcomeCredits == 0
                    ? 'None'
                    : '${plan.welcomeCredits}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('What this plan includes', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        for (final feature in plan.features)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.check, size: 18, color: colors.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(feature, style: theme.textTheme.bodyMedium),
                ),
              ],
            ),
          ),
        if (plan.features.isEmpty)
          Text(
            'Entitlements have not been configured yet.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 24),
        if (isCurrent)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceLow,
              borderRadius: AppRadii.allMd,
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: Text(
              'This is your current plan.',
              style: theme.textTheme.bodyMedium,
            ),
          )
        else
          ScPrimaryButton(
            label: _busy
                ? 'Activating…'
                : (catalogue.demoMode
                      ? 'Activate demo plan'
                      : 'Plan changes unavailable'),
            loading: _busy,
            onPressed: canActivate ? () => _activate(plan, catalogue) : null,
          ),
        if (!catalogue.demoMode) ...[
          const SizedBox(height: 8),
          Text(
            'Demo activation is disabled on this server. Real purchases are '
            'enabled only after a server-verified payment.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Credits are managed on the server. Activating a demo plan never '
          'represents a payment and never creates a paid subscription.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Future<void> _activate(BillingPlan plan, PlanCatalogue catalogue) async {
    final confirmed = await showDemoUpgradeSheet(
      context: context,
      plan: plan,
      currentBalance: catalogue.balance,
      generationCreditCost: catalogue.generationCreditCost,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(billingActionsProvider).upgradeDemo(plan.id);
      if (!mounted) return;
      showScToast(context, 'Demo plan activated. No payment was processed.');
    } catch (error) {
      if (!mounted) return;
      showScToast(context, billingErrorMessage(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});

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
