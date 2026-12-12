import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/glass/glass_dialog.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../../../core/widgets/inputs/sc_text_field.dart';
import '../../application/project_providers.dart';
import '../../data/project_failures.dart';
import '../../domain/project.dart';

/// Prompts for a copy title and duplicates the project server-side, including
/// its stored images. Returns the new project on success.
Future<Project?> showDuplicateProjectDialog({
  required BuildContext context,
  required Project project,
}) {
  return showScGlassDialog<Project>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _DuplicateProjectDialog(project: project),
  );
}

class _DuplicateProjectDialog extends ConsumerStatefulWidget {
  const _DuplicateProjectDialog({required this.project});

  final Project project;

  @override
  ConsumerState<_DuplicateProjectDialog> createState() =>
      _DuplicateProjectDialogState();
}

class _DuplicateProjectDialogState
    extends ConsumerState<_DuplicateProjectDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.project.displayTitle} (Copy)',
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _duplicate() async {
    if (_busy) return;
    final title = _controller.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Enter a title for the copy.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final copy = await ref
          .read(projectActionsProvider)
          .duplicateProject(widget.project, title: title);
      if (mounted) Navigator.of(context).pop(copy);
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Duplicate project', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Original: ${widget.project.displayTitle}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ScTextField(
            controller: _controller,
            label: 'New project title',
            enabled: !_busy,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _duplicate(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          ScPrimaryButton(
            label: _busy ? 'Duplicating…' : 'Duplicate',
            loading: _busy,
            onPressed: _duplicate,
          ),
          const SizedBox(height: 10),
          ScSecondaryButton(
            label: 'Cancel',
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
