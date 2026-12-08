import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/buttons/sc_secondary_button.dart';
import '../application/auth_flow.dart';
import 'widgets/auth_widgets.dart';

class AuthErrorScreen extends ConsumerWidget {
  const AuthErrorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flow = ref.watch(authFlowProvider);
    final colors = context.scColors;
    final message =
        flow.errorMessage ??
        'We could not complete authentication. Please try again.';

    return AuthScaffold(
      title: 'Something went wrong',
      subtitle: 'Your session could not be restored.',
      content: [
        AuthErrorBanner(message: message),
        const SizedBox(height: AppSpacing.lg),
        ScPrimaryButton(
          label: 'Try again',
          onPressed: () => ref.read(accountControllerProvider).retrySession(),
        ),
        const SizedBox(height: AppSpacing.sm),
        ScSecondaryButton(
          label: 'Sign out',
          onPressed: () => ref.read(accountControllerProvider).signOut(),
        ),
        const SizedBox(height: 16),
        Text(
          'If this keeps happening, check your network connection.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}
