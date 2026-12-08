import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/glass/glass_dialog.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../application/auth_flow.dart';

/// Confirmation for signing out, shared by Profile and Settings.
Future<bool> confirmSignOut(BuildContext context, WidgetRef ref) async {
  final result = await showScGlassDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colors = dialogContext.scColors;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Sign out?',
            style: Theme.of(dialogContext).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'You will need to sign in again to access your projects.',
            style: Theme.of(dialogContext).textTheme.bodyMedium
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.lg),
          ScPrimaryButton(
            label: 'Sign out',
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
          const SizedBox(height: 10),
          ScSecondaryButton(
            label: 'Cancel',
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
        ],
      );
    },
  );

  if (result == true && context.mounted) {
    await ref.read(accountControllerProvider).signOut();
  }
  return result ?? false;
}
