import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/theme_mode_controller.dart';
import '../../../core/widgets/layout/sc_page.dart';
import '../../../core/widgets/surfaces/sc_section_header.dart';
import '../../auth/application/auth_flow.dart';
import '../../auth/presentation/widgets/sign_out_dialog.dart';
import '../../billing/application/billing_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _modeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System default';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final flow = ref.watch(authFlowProvider);
    final mode = ref.watch(themeModeProvider);
    final billing = ref.watch(billingSummaryProvider);
    final billingSummary = billing.value;

    final billingSubtitle = billingSummary == null
        ? (billing.isLoading
              ? 'Loading plan and credit activity…'
              : (billing.hasError
                    ? 'Plan details could not load. Open to retry.'
                    : 'View plans and credit activity'))
        : '${billingSummary.account.balance} credits available';
    final billingValue = billingSummary == null
        ? (billing.isLoading ? 'Loading…' : '—')
        : billingSummary.plan.displayName;

    final name = flow.profile?.fullName.isNotEmpty == true
        ? flow.profile!.fullName
        : (flow.user?.displayName ?? 'Creator');
    final email = flow.profile?.email ?? flow.user?.email ?? '';

    return ScResponsivePage(
      children: [
        Text('Settings', style: theme.textTheme.headlineLarge),
        const SizedBox(height: 28),
        const ScSectionHeader(title: 'Account'),
        const SizedBox(height: 10),
        _SettingsGroup(
          children: [
            _SettingsRow(
              icon: Icons.person_outline,
              label: name,
              subtitle: email,
              onTap: () => context.push('/profile'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const ScSectionHeader(title: 'Projects'),
        const SizedBox(height: 10),
        _SettingsGroup(
          children: [
            _SettingsRow(
              icon: Icons.inventory_2_outlined,
              label: 'Archived projects',
              subtitle: 'Restore or permanently delete',
              onTap: () => context.push('/archive'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const ScSectionHeader(title: 'Appearance'),
        const SizedBox(height: 10),
        _SettingsGroup(
          children: [
            _SettingsRow(
              icon: Icons.contrast_outlined,
              label: 'Theme',
              value: _modeLabel(mode),
              onTap: () => context.push('/settings/appearance'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const ScSectionHeader(title: 'Plan and credits'),
        const SizedBox(height: 10),
        _SettingsGroup(
          children: [
            _SettingsRow(
              icon: Icons.workspace_premium_outlined,
              label: 'Plan & credits',
              subtitle: billingSubtitle,
              value: billingValue,
              onTap: () => context.push('/billing'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const ScSectionHeader(title: 'Legal'),
        const SizedBox(height: 10),
        _SettingsGroup(
          children: [
            _SettingsRow(
              icon: Icons.description_outlined,
              label: 'Terms and Conditions',
              onTap: () => context.push('/legal/terms'),
            ),
            _divider(colors),
            _SettingsRow(
              icon: Icons.privacy_tip_outlined,
              label: 'Privacy Policy',
              onTap: () => context.push('/legal/privacy'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _SettingsGroup(
          children: [
            _SettingsRow(
              icon: Icons.logout,
              label: 'Sign out',
              destructive: true,
              onTap: () => confirmSignOut(context, ref),
            ),
          ],
        ),
        const SizedBox(height: 28),
        const ScSectionHeader(title: 'About'),
        const SizedBox(height: 10),
        const _AboutBrandCard(),
        const SizedBox(height: 10),
        _SettingsGroup(
          children: [
            const _SettingsRow(
              icon: Icons.apps,
              label: 'StillCraft',
              value: '1.0.0',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Projects are stored in Supabase and remain available after restart.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  static Widget _divider(ScColors colors) {
    return Divider(
      height: 1,
      indent: 16,
      endIndent: 16,
      color: colors.outlineVariant.withValues(alpha: 0.4),
    );
  }
}

class _AboutBrandCard extends StatelessWidget {
  const _AboutBrandCard();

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
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surfaceHigh,
              borderRadius: AppRadii.allMd,
            ),
            child: Image.asset(
              'assets/brand/mark_white_1024.png',
              cacheWidth: 156,
              fit: BoxFit.contain,
              color: colors.onSurface,
              colorBlendMode: BlendMode.srcIn,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Image.asset(
                  'assets/brand/wordmark_white.png',
                  height: 22,
                  alignment: Alignment.centerLeft,
                  cacheWidth: 360,
                  color: colors.onSurface,
                  colorBlendMode: BlendMode.srcIn,
                  semanticLabel: 'StillCraft',
                ),
                const SizedBox(height: 4),
                Text(
                  'AI thumbnail studio for creators',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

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

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.label,
    this.subtitle,
    this.value,
    this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final String? value;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final foreground = destructive ? colors.error : colors.onSurface;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: destructive ? colors.error : colors.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(color: foreground),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ),
          ],
          if (onTap != null) ...[
            const SizedBox(width: 6),
            Icon(Icons.chevron_right, size: 20, color: colors.onSurfaceVariant),
          ],
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}
