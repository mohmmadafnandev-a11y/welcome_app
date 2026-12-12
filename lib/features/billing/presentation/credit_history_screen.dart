import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../domain/billing_models.dart';
import 'widgets/billing_widgets.dart';

class CreditHistoryScreen extends ConsumerWidget {
  const CreditHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(creditHistoryProvider);
    final theme = Theme.of(context);
    final colors = context.scColors;

    return Scaffold(
      body: ScResponsivePage(
        topPadding: 4,
        children: [
          ScTopBar(
            title: 'Credit history',
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: () => ref.invalidate(creditHistoryProvider),
                icon: Icon(Icons.refresh, color: colors.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ScContentSwitcher(
            child: history.when(
              loading: () => const Padding(
                key: ValueKey('history-loading'),
                padding: EdgeInsets.symmetric(vertical: 12),
                child: ScLoadingSkeleton(rows: 5, rowHeight: 64),
              ),
              error: (error, stackTrace) => ScErrorState(
                key: const ValueKey('history-error'),
                title: 'History could not load',
                message: billingErrorMessage(error),
                onRetry: () => ref.invalidate(creditHistoryProvider),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const ScEmptyState(
                    key: ValueKey('history-empty'),
                    icon: Icons.receipt_long_outlined,
                    title: 'No credit activity yet',
                    message:
                        'Welcome credits, plan allocations, generation charges '
                        'and refunds appear here.',
                  );
                }
                return Column(
                  key: const ValueKey('history-content'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Newest first. Every entry is written by the server, not by '
                      'this app.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: AppRadii.allMd,
                        border: Border.all(
                          color: colors.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (
                            var index = 0;
                            index < items.length;
                            index++
                          ) ...[
                            _HistoryRow(transaction: items[index]),
                            if (index != items.length - 1)
                              Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                                color: colors.outlineVariant.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                          ],
                        ],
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

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.transaction});

  final CreditTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            transaction.isCredit
                ? Icons.add_circle_outline
                : Icons.remove_circle_outline,
            size: 20,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(transaction.kindLabel, style: theme.textTheme.bodyLarge),
                if (transaction.description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    transaction.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  billingDateTimeLabel(transaction.createdAt),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                transaction.amountLabel,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: transaction.isCredit
                      ? colors.onSurface
                      : colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Balance ${transaction.balanceAfter}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
