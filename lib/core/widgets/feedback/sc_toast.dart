import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Consistent, unobtrusive feedback for completed or failed actions.
///
/// Consecutive toasts replace each other instead of stacking, and failures
/// always use the error treatment. It never announces success by itself:
/// callers only show a toast after the real operation completed.
void showScToast(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  final colors = context.scColors;
  final icon = error ? Icons.error_outline : Icons.check_circle_outline;
  final background = error ? colors.errorContainer : colors.primary;
  final foreground = error ? colors.error : colors.onPrimary;

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: background,
        elevation: 0,
        margin: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            Icon(icon, size: 18, color: foreground),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
}
