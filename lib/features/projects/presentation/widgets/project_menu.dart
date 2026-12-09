import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/glass/glass_sheet.dart';
import '../../../../core/theme/app_colors.dart';
import '../../application/project_providers.dart';
import '../../data/project_failures.dart';
import '../../domain/project.dart';
import 'duplicate_project_dialog.dart';
import 'project_confirmations.dart';

enum ProjectMenuAction { open, edit, duplicate, archive, restore, delete }

Future<ProjectMenuAction?> showProjectMenuSheet({
  required BuildContext context,
  required Project project,
}) {
  return showScGlassSheet<ProjectMenuAction>(
    context: context,
    builder: (sheetContext) => _ProjectMenuContent(project: project),
  );
}

class _ProjectMenuContent extends StatelessWidget {
  const _ProjectMenuContent({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Text(
            project.displayTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        if (!project.isArchived) ...[
          _MenuRow(
            icon: Icons.open_in_new,
            label: 'Open',
            onTap: () => Navigator.of(context).pop(ProjectMenuAction.open),
          ),
          _MenuRow(
            icon: Icons.edit_outlined,
            label: 'Edit',
            onTap: () => Navigator.of(context).pop(ProjectMenuAction.edit),
          ),
          _MenuRow(
            icon: Icons.content_copy_outlined,
            label: 'Duplicate',
            onTap: () => Navigator.of(context).pop(ProjectMenuAction.duplicate),
          ),
          _MenuRow(
            icon: Icons.inventory_2_outlined,
            label: 'Archive',
            onTap: () => Navigator.of(context).pop(ProjectMenuAction.archive),
          ),
        ] else ...[
          _MenuRow(
            icon: Icons.open_in_new,
            label: 'Open details',
            onTap: () => Navigator.of(context).pop(ProjectMenuAction.open),
          ),
          _MenuRow(
            icon: Icons.unarchive_outlined,
            label: 'Restore',
            onTap: () => Navigator.of(context).pop(ProjectMenuAction.restore),
          ),
        ],
        Divider(
          height: 17,
          color: colors.outlineVariant.withValues(alpha: 0.45),
        ),
        _MenuRow(
          icon: Icons.delete_outline,
          label: project.isArchived ? 'Delete permanently' : 'Delete',
          destructive: true,
          onTap: () => Navigator.of(context).pop(ProjectMenuAction.delete),
        ),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final foreground = destructive ? colors.error : colors.onSurface;

    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(color: foreground),
                  ),
                ),
                const SizedBox(width: 12),
                Icon(icon, size: 20, color: foreground),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Runs the selected menu action with confirmations and real error feedback.
///
/// When [popOnRemove] is true (details screen), a successful archive or delete
/// returns to the previous screen.
Future<void> handleProjectMenuAction({
  required BuildContext context,
  required WidgetRef ref,
  required Project project,
  required ProjectMenuAction action,
  bool popOnRemove = false,
}) async {
  final actions = ref.read(projectActionsProvider);
  switch (action) {
    case ProjectMenuAction.open:
      context.push('/projects/${project.id}');
      return;
    case ProjectMenuAction.edit:
      if (project.isArchived) {
        return;
      }
      context.push('/projects/${project.id}/edit');
      return;
    case ProjectMenuAction.duplicate:
      final copy = await showDuplicateProjectDialog(
        context: context,
        project: project,
      );
      if (copy == null || !context.mounted) return;
      showProjectMessage(context, 'Project duplicated.');
      context.push('/projects/${copy.id}');
      return;
    case ProjectMenuAction.archive:
      final confirmed = await showProjectConfirmation(
        context: context,
        title: 'Move to archive?',
        message: 'You can restore this project later.',
        confirmLabel: 'Archive',
        action: () => actions.archiveProject(project.id),
      );
      if (!confirmed || !context.mounted) return;
      showProjectMessage(context, 'Project archived.');
      if (popOnRemove) context.pop();
      return;
    case ProjectMenuAction.restore:
      try {
        await actions.unarchiveProject(project.id);
        if (context.mounted) showProjectMessage(context, 'Project restored.');
      } catch (error) {
        if (context.mounted) {
          showProjectMessage(context, projectErrorMessage(error), error: true);
        }
      }
      return;
    case ProjectMenuAction.delete:
      final confirmed = await showProjectConfirmation(
        context: context,
        title: 'Delete project?',
        message:
            'This project and its reference images will be permanently '
            'deleted. This cannot be undone.',
        confirmLabel: 'Delete',
        destructive: true,
        action: () => actions.deleteProject(project.id),
      );
      if (!confirmed || !context.mounted) return;
      showProjectMessage(context, 'Project deleted.');
      if (popOnRemove) context.pop();
      return;
  }
}

void showProjectMessage(
  BuildContext context,
  String message, {
  bool error = false,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final colors = context.scColors;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(color: error ? colors.onError : colors.onPrimary),
        ),
        backgroundColor: error ? colors.errorContainer : colors.primary,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
}
