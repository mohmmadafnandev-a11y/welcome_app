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

/// Purchase foundation only. No pack can be bought in this build: there is no
/// payment provider, no checkout and no button that silently adds credits.
class PurchaseCreditsScreen extends ConsumerWidget {
  const PurchaseCreditsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packs = ref.watch(creditPacksProvider);
    final theme = Theme.of(context);
    final colors = context.scColors;

    return Scaffold(
      body: ScResponsivePage(
        topPadding: 4,
        children: [
          const ScTopBar(title: 'Buy credits'),
          const SizedBox(height: 12),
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
                    'Credit purchases are not available in this build. There is '
                    'no checkout and no payment is processed. Packs below are a '
                    'catalogue preview, not a Buy button.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          ScContentSwitcher(
            child: packs.when(
              loading: () => const Padding(
                key: ValueKey('packs-loading'),
                padding: EdgeInsets.symmetric(vertical: 12),
                child: ScLoadingSkeleton(rows: 3, rowHeight: 128),
              ),
              error: (error, stackTrace) => ScErrorState(
                key: const ValueKey('packs-error'),
                title: 'Credit packs could not load',
                message: billingErrorMessage(error),
                onRetry: () => ref.invalidate(creditPacksProvider),
              ),
              data: (catalogue) {
                if (catalogue.packs.isEmpty) {
                  return const ScEmptyState(
                    key: ValueKey('packs-empty'),
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'No packs configured',
                    message: 'Credit packs will appear here when they are configured.',
                  );
                }
                return Column(
                  key: const ValueKey('packs-content'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final pack in catalogue.packs) ...[
                      _PackCard(
                        pack: pack,
                        enabled:
                            catalogue.purchasesAvailable && pack.isAvailable,
                      ),
                      const SizedBox(height: 10),
                    ],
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

class _PackCard extends StatelessWidget {
  const _PackCard({required this.pack, required this.enabled});

  final CreditPack pack;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  pack.displayName,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(
                '${pack.credits} credits',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (pack.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              pack.description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(pack.priceLabel, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: null,
              style: FilledButton.styleFrom(
                backgroundColor: colors.surfaceHighest,
                foregroundColor: colors.onSurfaceVariant,
                disabledBackgroundColor: colors.surfaceHighest,
                disabledForegroundColor: colors.onSurfaceVariant,
                elevation: 0,
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadii.allMd,
                ),
              ),
              child: Text(
                enabled ? 'Checkout is not enabled' : 'Not available yet',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
