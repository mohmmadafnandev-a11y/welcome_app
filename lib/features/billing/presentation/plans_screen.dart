import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/motion/sc_content_switcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/widgets/layout/sc_page.dart';
import '../../../core/widgets/layout/sc_top_bar.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../../core/widgets/states/sc_loading_skeleton.dart';
import '../application/billing_providers.dart';
import '../data/billing_failures.dart';
import 'widgets/billing_widgets.dart';

class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(planCatalogueProvider);
    final colors = context.scColors;
    final theme = Theme.of(context);

    return Scaffold(
      body: ScResponsivePage(
        topPadding: 4,
        children: [
          const ScTopBar(title: 'Plans'),
          const SizedBox(height: 12),
          ScContentSwitcher(
            child: catalogue.when(
              loading: () => const Padding(
                key: ValueKey('plans-loading'),
                padding: EdgeInsets.symmetric(vertical: 12),
                child: ScLoadingSkeleton(rows: 3, rowHeight: 148),
              ),
              error: (error, stackTrace) => ScErrorState(
                key: const ValueKey('plans-error'),
                title: 'Plans could not load',
                message: billingErrorMessage(error),
                onRetry: () => ref.invalidate(planCatalogueProvider),
              ),
              data: (value) {
                if (value.plans.isEmpty) {
                  return const ScEmptyState(
                    key: ValueKey('plans-empty'),
                    icon: Icons.workspace_premium_outlined,
                    title: 'No plans configured',
                    message:
                        'Plans will appear here when the server catalogue is '
                        'populated.',
                  );
                }
                return Column(
                  key: const ValueKey('plans-content'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Balance: ${value.balance} credits',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      value.demoMode
                          ? 'Demo mode is enabled on this server. You can activate a '
                                'plan for testing; no payment is processed.'
                          : 'Plan changes are unavailable in this build. No payment is '
                                'processed.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 18),
                    for (final plan in value.plans) ...[
                      PlanTile(
                        plan: plan,
                        isCurrent: plan.id == value.currentPlanId,
                        onTap: () => context.push('/billing/plans/${plan.id}'),
                        onActivate: plan.id == value.currentPlanId
                            ? null
                            : () => context.push('/billing/plans/${plan.id}'),
                        activationLabel: 'View plan',
                      ),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 18),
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
                        'Monthly allowances and prices are configuration entries. '
                        'Where they are not decided, this screen says they are to be '
                        'announced instead of showing a made-up number.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
