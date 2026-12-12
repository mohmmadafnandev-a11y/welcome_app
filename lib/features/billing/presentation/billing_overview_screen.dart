import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/motion/sc_content_switcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/widgets/layout/sc_page.dart';
import '../../../core/widgets/layout/sc_top_bar.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../../core/widgets/states/sc_loading_skeleton.dart';
import '../../../core/widgets/surfaces/sc_section_header.dart';
import '../application/billing_providers.dart';
import '../data/billing_failures.dart';
import 'widgets/billing_widgets.dart';

/// The single place where the plan, balance, usage and honest "not yet
/// available" purchase state are explained.
class BillingOverviewScreen extends ConsumerWidget {
  const BillingOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(billingSummaryProvider);
    final theme = Theme.of(context);
    final colors = context.scColors;

    return Scaffold(
      body: ScResponsivePage(
        topPadding: 4,
        children: [
          ScTopBar(
            title: 'Plan & credits',
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: () => ref.read(billingActionsProvider).refresh(),
                icon: Icon(Icons.refresh, color: colors.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ScContentSwitcher(
            child: summary.when(
              loading: () => const Padding(
                key: ValueKey('billing-loading'),
                padding: EdgeInsets.symmetric(vertical: 12),
                child: ScLoadingSkeleton(rows: 4, rowHeight: 76),
              ),
              error: (error, stackTrace) => ScErrorState(
                key: const ValueKey('billing-error'),
                title: 'Plan and credits could not load',
                message: billingErrorMessage(error),
                onRetry: () => ref.invalidate(billingSummaryProvider),
              ),
              data: (value) => Column(
                key: const ValueKey('billing-content'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CreditBalanceCard(
                    summary: value,
                    onViewPlans: () => context.push('/billing/plans'),
                    onViewHistory: () => context.push('/billing/history'),
                  ),
                  const SizedBox(height: 24),
                  const ScSectionHeader(title: 'Manage'),
                  const SizedBox(height: 10),
                  _Group(
                    children: [
                      _GroupRow(
                        icon: Icons.workspace_premium_outlined,
                        label: 'Plans',
                        subtitle: value.demoMode
                            ? 'Demo activation is available'
                            : 'Plan changes are unavailable',
                        onTap: () => context.push('/billing/plans'),
                      ),
                      _divider(colors),
                      _GroupRow(
                        icon: Icons.receipt_long_outlined,
                        label: 'Credit history',
                        subtitle: 'Every charge and refund',
                        onTap: () => context.push('/billing/history'),
                      ),
                      _divider(colors),
                      _GroupRow(
                        icon: Icons.account_balance_wallet_outlined,
                        label: 'Buy credits',
                        subtitle: 'Not available in this build',
                        onTap: () => context.push('/billing/credits'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const ScSectionHeader(title: 'How credits work'),
                  const SizedBox(height: 10),
                  Text(
                    'Each generated variation costs '
                    '${value.generationCreditCost} credits and each edit costs '
                    '${value.editCreditCost} credits. Credits are deducted on the '
                    'server when a job starts. Variations that fail or are '
                    'cancelled are refunded automatically.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Balances are stored on the server. This app never changes a '
                    'balance directly and never trusts a client-provided credit '
                    'value.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceLow,
                      borderRadius: AppRadii.allMd,
                      border: Border.all(
                        color: colors.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Dark and light themes, large text and small screens '
                            'are supported. Prices and monthly allowances are '
                            'placeholders until they are configured.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _divider(ScColors colors) => Divider(
    height: 1,
    indent: 16,
    endIndent: 16,
    color: colors.outlineVariant.withValues(alpha: 0.4),
  );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 20, color: colors.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
