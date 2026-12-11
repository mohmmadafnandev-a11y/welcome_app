import 'package:flutter/material.dart';

import '../../../../core/glass/glass_sheet.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../../projects/domain/project.dart';

/// Confirms project generation settings. The project itself owns quantity,
/// style and aspect ratio; this sheet never overrides them with unchecked
/// client values.
Future<bool> showGenerateSheet({
  required BuildContext context,
  required Project project,
  required int referenceCount,
}) async {
  final result = await showScGlassSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) =>
        _GenerateSheet(project: project, referenceCount: referenceCount),
  );
  return result == true;
}

class _GenerateSheet extends StatelessWidget {
  const _GenerateSheet({required this.project, required this.referenceCount});

  final Project project;
  final int referenceCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Generate thumbnails', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            project.displayTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Pill(label: '${project.imageQuantity} variations'),
              _Pill(label: project.aspectRatio.label),
              _Pill(label: project.styleLabel),
              if (referenceCount > 0)
                _Pill(
                  label:
                      '$referenceCount reference${referenceCount == 1 ? '' : 's'}',
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _Note(
            icon: Icons.auto_awesome_outlined,
            text: referenceCount > 0
                ? 'Your reference images guide the art direction. The configured '
                      'image model receives a written description of them; it '
                      'does not receive the original files directly.'
                : 'The art director plans composition, lighting and identity '
                      'from your title, description, keywords and thumbnail idea.',
          ),
          const SizedBox(height: 10),
          _Note(
            icon: Icons.schedule_outlined,
            text:
                'This can take a minute. You can leave this screen; the job '
                'continues and Home shows its real stage. Nothing is fabricated.',
          ),
          const SizedBox(height: AppSpacing.md),
          ScPrimaryButton(
            label: 'Start generation',
            icon: Icons.auto_awesome,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: 8),
          ScSecondaryButton(
            label: 'Not now',
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: AppRadii.pill,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Text(label, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: colors.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant, height: 1.35),
          ),
        ),
      ],
    );
  }
}
