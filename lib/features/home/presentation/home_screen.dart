import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/layout/sc_page.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/surfaces/sc_section_header.dart';
import '../../auth/application/auth_flow.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.scColors;
    final flow = ref.watch(authFlowProvider);
    final displayName = flow.profile?.fullName ?? flow.user?.displayName ?? '';
    final firstName = displayName.trim().isEmpty
        ? 'Creator'
        : displayName.trim().split(RegExp(r'\s+')).first;
    final initials = flow.profile?.initials ?? flow.user?.initials ?? '?';

    return ScResponsivePage(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _greeting(),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(firstName, style: theme.textTheme.headlineLarge),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              button: true,
              label: 'Account',
              child: InkWell(
                onTap: () => context.push('/profile'),
                customBorder: const CircleBorder(),
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.surfaceHigh,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Text(initials, style: theme.textTheme.titleSmall),
                ),
              ),
            ),
          ],
        ),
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
