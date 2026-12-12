import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../../core/widgets/layout/sc_top_bar.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../../core/widgets/states/sc_loading_indicator.dart';
import '../../projects/application/project_providers.dart';
import '../../projects/domain/project_image.dart';
import '../../projects/presentation/widgets/project_menu.dart';
import '../application/generation_providers.dart';
import '../data/generation_failures.dart';
import '../domain/generation_job.dart';
import 'widgets/before_after_slider.dart';
import 'widgets/edit_history_sheet.dart';
import 'widgets/generation_status_card.dart';

class EditResultScreen extends ConsumerWidget {
  const EditResultScreen({super.key, required this.jobId});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = ref.watch(jobViewProvider(jobId));
    return job.when(
      loading: () => const Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              ScTopBar(title: 'Edit result'),
              Expanded(child: ScLoadingView(label: 'Loading edit')),
            ],
          ),
        ),
      ),
      error: (error, stackTrace) => Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const ScTopBar(title: 'Edit result'),
              Expanded(
                child: ScErrorState(
                  title: 'Edit could not load',
                  message: generationErrorMessage(error),
                  onRetry: () => ref.invalidate(jobViewProvider(jobId)),
                ),
              ),
            ],
          ),
        ),
      ),
      data: (view) {
        final status = view.job.status;
        if (view.job.isActive) {
          return _ProgressScreen(view: view);
        }
        if (status == GenerationJobStatus.cancelled) {
          return Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  const ScTopBar(title: 'Edit result'),
                  Expanded(
                    child: ScEmptyState(
                      icon: Icons.close,
                      title: 'Edit cancelled',
                      message: 'The original thumbnail was not changed.',
                      action: ScSecondaryButton(
                        label: 'Back to thumbnail',
                        expand: false,
                        onPressed: () => context.pop(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        final completed = view.completedOutputs.isEmpty
            ? null
            : view.completedOutputs.first;
        if (completed == null || completed.imageId == null) {
          return Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  const ScTopBar(title: 'Edit result'),
                  Expanded(
                    child: ScErrorState(
                      title: 'Edit did not finish',
                      message:
                          view.job.errorMessage ??
                          'The provider did not return an edited image.',
                      onRetry: () => _retry(context, ref, view.job),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return _ResultBody(view: view, output: completed);
      },
    );
  }

  static Future<void> _retry(
    BuildContext context,
    WidgetRef ref,
    GenerationJob job,
  ) async {
    try {
      await ref.read(generationActionsProvider).retryJob(job);
      if (context.mounted) {
        showProjectMessage(context, 'Retrying the edit.');
      }
    } catch (error) {
      if (context.mounted) {
        showProjectMessage(context, generationErrorMessage(error), error: true);
      }
    }
  }
}

class _ProgressScreen extends ConsumerWidget {
  const _ProgressScreen({required this.view});

  final GenerationJobView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScTopBar(title: 'Applying edit', showBack: false),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GenerationStatusCard(
                          job: view.job,
                          onCancel: () => _cancel(context, ref, view.job),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'This stays on the server. You can go back and the '
                          'result will be in editing history when it finishes.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: context.scColors.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    GenerationJob job,
  ) async {
    try {
      await ref.read(generationActionsProvider).cancelJob(job);
      if (context.mounted) {
        showProjectMessage(context, 'Edit cancelled.');
        context.pop();
      }
    } catch (error) {
      if (context.mounted) {
        showProjectMessage(context, generationErrorMessage(error), error: true);
      }
    }
  }
}

class _ResultBody extends ConsumerWidget {
  const _ResultBody({required this.view, required this.output});

  final GenerationJobView view;
  final GenerationOutput output;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final image = ref.watch(projectImageProvider(output.imageId!)).value;
    final parentId = output.parentImageId;
    final parent = parentId == null
        ? null
        : ref.watch(projectImageProvider(parentId)).value;
    if (image == null || parent == null) {
      return const Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              ScTopBar(title: 'Edit result'),
              Expanded(child: ScLoadingView(label: 'Loading comparison')),
            ],
          ),
        ),
      );
    }

    final ratio = _ratio(parent);
    final projectId = view.job.projectId;
    final editId = '${view.job.id}-edit';
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScTopBar(
              title: 'Edit result',
              actions: [
                IconButton(
                  tooltip: 'Editing history',
                  onPressed: () => showEditHistorySheet(
                    context: context,
                    projectId: projectId,
                  ),
                  icon: const Icon(Icons.history),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        BeforeAfterSlider(
                          beforePath: parent.storagePath,
                          afterPath: image.storagePath,
                          aspectRatio: ratio,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Drag the divider to compare. The original image is '
                          'preserved and every completed edit is kept.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: colors.surfaceLow,
                            borderRadius: AppRadii.allMd,
                            border: Border.all(
                              color: colors.outlineVariant.withValues(
                                alpha: 0.5,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Instruction',
                                style: theme.textTheme.labelLarge,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                output.editInstruction,
                                style: theme.textTheme.bodyMedium,
                              ),
                              if ((output.model ?? '').isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  '${output.provider} · ${output.model}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ScPrimaryButton(
                          label: 'Keep changes',
                          icon: Icons.check,
                          onPressed: () => _keep(
                            context,
                            ref,
                            editId: editId,
                            projectId: projectId,
                            image: image,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ScSecondaryButton(
                              label: 'Edit again',
                              icon: Icons.brush_outlined,
                              expand: false,
                              height: 44,
                              onPressed: () =>
                                  context.push('/images/${image.id}/edit'),
                            ),
                            ScSecondaryButton(
                              label: 'Open original',
                              icon: Icons.undo,
                              expand: false,
                              height: 44,
                              onPressed: () =>
                                  context.push('/images/${parent.id}'),
                            ),
                            ScSecondaryButton(
                              label: 'Redo result',
                              icon: Icons.redo,
                              expand: false,
                              height: 44,
                              onPressed: () =>
                                  context.push('/images/${image.id}'),
                            ),
                            ScSecondaryButton(
                              label: 'History',
                              icon: Icons.history,
                              expand: false,
                              height: 44,
                              onPressed: () => showEditHistorySheet(
                                context: context,
                                projectId: projectId,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Keep changes makes this edit the project thumbnail '
                          'and keeps the original image in editing history.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _keep(
    BuildContext context,
    WidgetRef ref, {
    required String editId,
    required String projectId,
    required ProjectImage image,
  }) async {
    try {
      await ref
          .read(generationActionsProvider)
          .keepEdit(editId: editId, projectId: projectId);
      if (!context.mounted) return;
      showProjectMessage(context, 'Edit kept as the project thumbnail.');
      context.pushReplacement('/images/${image.id}');
    } catch (error) {
      if (context.mounted) {
        showProjectMessage(context, generationErrorMessage(error), error: true);
      }
    }
  }

  static double _ratio(ProjectImage image) {
    final width = image.width;
    final height = image.height;
    if (width == null || height == null || height <= 0) return 16 / 9;
    return (width / height).clamp(0.4, 2.5);
  }
}
