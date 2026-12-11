import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../domain/generation_job.dart';

/// Honest job status. Progress is completed/requested, never an invented
/// percentage; when nothing is complete the bar is indeterminate and labelled
/// by stage.
class GenerationStatusCard extends StatelessWidget {
  const GenerationStatusCard({
    super.key,
    required this.job,
    this.onOpen,
    this.onRetry,
    this.onCancel,
    this.onResume,
    this.compact = false,
  });

  final GenerationJob job;
  final VoidCallback? onOpen;
  final VoidCallback? onRetry;
  final VoidCallback? onCancel;
  final VoidCallback? onResume;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final failed = job.status == GenerationJobStatus.failed;
    final partial = job.status == GenerationJobStatus.partiallyCompleted;
    final active = job.isActive;
    final accent = failed || partial ? colors.error : colors.onSurface;
    final progress = job.requestedCount == 0
        ? 0.0
        : (job.completedCount / job.requestedCount).clamp(0.0, 1.0);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        borderRadius: AppRadii.allMd,
        child: Container(
          padding: EdgeInsets.all(compact ? 14 : 16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadii.allMd,
            border: Border.all(
              color: (failed || partial)
                  ? colors.error.withValues(alpha: 0.45)
                  : colors.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    active
                        ? Icons.auto_awesome_outlined
                        : failed
                        ? Icons.error_outline
                        : Icons.check_circle_outline,
                    size: 18,
                    color: accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      job.isEdit ? 'Editing thumbnail' : 'Thumbnail generation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  if (job.isActive)
                    Text(
                      job.countsLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                job.displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  minHeight: 4,
                  value: active && progress > 0
                      ? progress
                      : (active ? null : 1),
                  backgroundColor: colors.surfaceHigh,
                  color: (failed || partial) ? colors.error : colors.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                active
                    ? '${job.status.label} · ${job.completedCount} of ${job.requestedCount} ready'
                    : (job.errorMessage ?? job.status.label),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: (failed || partial)
                      ? colors.error
                      : colors.onSurfaceVariant,
                ),
              ),
              if (!compact &&
                  (onRetry != null ||
                      onCancel != null ||
                      onResume != null)) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (active && onCancel != null)
                      ScSecondaryButton(
                        label: 'Cancel',
                        icon: Icons.close,
                        expand: false,
                        height: 38,
                        onPressed: onCancel,
                      ),
                    if (active && onResume != null)
                      ScSecondaryButton(
                        label: 'Resume',
                        icon: Icons.refresh,
                        expand: false,
                        height: 38,
                        onPressed: onResume,
                      ),
                    if (!active && onRetry != null)
                      ScSecondaryButton(
                        label: 'Retry failed',
                        icon: Icons.refresh,
                        expand: false,
                        height: 38,
                        onPressed: onRetry,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
