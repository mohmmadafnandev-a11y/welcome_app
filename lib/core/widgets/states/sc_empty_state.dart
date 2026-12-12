import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

/// Shared empty state. Used only with truthful copy — never fake data.
///
/// [compact] is for sheets and inline sections where a full-height empty state
/// would be too heavy. Every state has one short title, one explanation and an
/// optional action.
class ScEmptyState extends StatelessWidget {
  const ScEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final textTheme = Theme.of(context).textTheme;
    final iconBox = compact ? 44.0 : 64.0;

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: compact ? 20 : 40,
        horizontal: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: iconBox,
            height: iconBox,
            decoration: BoxDecoration(
              color: colors.surfaceLow,
              borderRadius: AppRadii.allLg,
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Icon(
              icon,
              size: compact ? 20 : 26,
              color: colors.onSurfaceVariant,
            ),
          ),
          SizedBox(height: compact ? 12 : 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: compact ? textTheme.titleSmall : textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: (compact ? textTheme.bodySmall : textTheme.bodyMedium)
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
          if (action != null) ...[
            SizedBox(height: compact ? 16 : 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: action!,
            ),
          ],
        ],
      ),
    );
  }
}
