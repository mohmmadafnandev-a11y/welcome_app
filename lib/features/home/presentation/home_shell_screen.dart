import 'package:flutter/material.dart';

import '../../../core/widgets/layout/sc_page.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/surfaces/sc_section_header.dart';

class HomeShellScreen extends StatelessWidget {
  const HomeShellScreen({super.key});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ScResponsivePage(
      children: [
        Text(
          _greeting(),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text('StillCraft', style: theme.textTheme.headlineLarge),
        const SizedBox(height: 32),
        const ScSectionHeader(title: 'Recent projects'),
        const SizedBox(height: 8),
        const ScEmptyState(
          icon: Icons.filter_frames_outlined,
          title: 'Your studio starts here',
          message: 'Projects you create will appear here.',
        ),
      ],
    );
  }
}
