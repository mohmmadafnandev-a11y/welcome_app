import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/layout/sc_page.dart';
import '../../../core/widgets/surfaces/sc_card.dart';
import '../../../core/widgets/surfaces/sc_section_header.dart';

class SettingsShellScreen extends StatelessWidget {
  const SettingsShellScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);

    return ScResponsivePage(
      children: [
        Text('Settings', style: theme.textTheme.headlineLarge),
        const SizedBox(height: 28),
        const ScSectionHeader(title: 'Appearance'),
        const SizedBox(height: 10),
        ScCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: _InfoRow(
            icon: Icons.contrast_outlined,
            label: 'Theme',
            value: 'System default',
          ),
        ),
        const SizedBox(height: 28),
        const ScSectionHeader(title: 'About'),
        const SizedBox(height: 10),
        ScCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _InfoRow(
                icon: Icons.apps,
                label: 'Application',
                value: 'StillCraft',
                horizontalPadding: 16,
              ),
              Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: colors.outlineVariant.withValues(alpha: 0.4),
              ),
              _InfoRow(
                icon: Icons.info_outline,
                label: 'Version',
                value: '1.0.0',
                horizontalPadding: 16,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Account, project and legal settings will appear once those features are implemented.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.horizontalPadding = 0,
  });

  final IconData icon;
  final String label;
  final String value;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: horizontalPadding == 0 ? 0 : 14,
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
          const SizedBox(width: 12),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
