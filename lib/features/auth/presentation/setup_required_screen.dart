import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/branding/sc_brand_mark.dart';
import '../../../core/theme/app_radii.dart';
import '../../../services/auth/auth_providers.dart';
import 'widgets/auth_widgets.dart';

/// Shown when the build has no Firebase/Supabase configuration. It never
/// pretends authentication is available.
class SetupRequiredScreen extends ConsumerWidget {
  const SetupRequiredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final environment = ref.watch(appEnvironmentProvider);
    final colors = context.scColors;
    final theme = Theme.of(context);
    final missing = environment.missingConfiguration;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ScBrandMark(),
                  const SizedBox(height: 32),
                  Text(
                    'Configuration required',
                    style: theme.textTheme.displayMedium,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'This build has no Firebase or Supabase credentials, so '
                    'authentication is intentionally disabled. Nothing is faked.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  if (environment.initializationError != null) ...[
                    const SizedBox(height: 16),
                    AuthErrorBanner(message: environment.initializationError!),
                  ],
                  const SizedBox(height: 24),
                  if (missing.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surfaceLow,
                        borderRadius: AppRadii.allMd,
                        border: Border.all(
                          color: colors.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Missing build values',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 10),
                          for (final item in missing)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: SelectableText(
                                item,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 20),
                  Text(
                    'Provide them with --dart-define, or a local --dart-define-from-file '
                    'file that is never committed. Firebase must be initialized and '
                    'Supabase must have Firebase third-party auth enabled. '
                    'Full steps are in docs/part2/setup.md. Restart the app after '
                    'configuration changes.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
