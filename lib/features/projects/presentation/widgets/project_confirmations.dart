import 'package:flutter/material.dart';

import '../../../../core/glass/glass_dialog.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../data/project_failures.dart';

/// Confirms an action, runs it while busy, and only closes after the backend
/// confirms success. Failures stay in the dialog with a readable message.
Future<bool> showProjectConfirmation({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  required Future<void> Function() action,
  bool destructive = false,
}) async {
  final result = await showScGlassDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return _ActionDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        action: action,
        destructive: destructive,
      );
    },
  );
  return result ?? false;
}

class _ActionDialog extends StatefulWidget {
  const _ActionDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.action,
    required this.destructive,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final Future<void> Function() action;
  final bool destructive;

  @override
  State<_ActionDialog> createState() => _ActionDialogState();
}

class _ActionDialogState extends State<_ActionDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.action();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _error = projectErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);

    return SingleChildScrollView(
      child: PopScope(
        canPop: !_busy,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              widget.message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            ScPrimaryButton(
              label: widget.confirmLabel,
              loading: _busy,
              onPressed: _confirm,
              backgroundColor: widget.destructive
                  ? colors.errorContainer
                  : null,
              foregroundColor: widget.destructive ? colors.error : null,
            ),
            const SizedBox(height: 10),
            ScSecondaryButton(
              label: 'Cancel',
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
  }
}
