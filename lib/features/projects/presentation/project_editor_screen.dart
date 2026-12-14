import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/glass/glass_sheet.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../../core/widgets/inputs/sc_multiline_field.dart';
import '../../../core/widgets/inputs/sc_text_field.dart';
import '../../../core/widgets/layout/sc_top_bar.dart';
import '../../../core/widgets/selection/sc_segmented_control.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../../core/widgets/states/sc_loading_skeleton.dart';
import '../../generation/domain/style_selection.dart';
import '../application/pending_reference.dart';
import '../application/project_providers.dart';
import '../data/project_failures.dart';
import '../domain/project.dart';
import '../domain/project_details.dart';
import '../domain/project_image.dart';
import '../domain/project_input.dart';
import '../domain/project_preferences.dart';
import '../domain/project_validation.dart';
import 'widgets/project_form_widgets.dart';
import 'widgets/project_menu.dart';
import 'widgets/reference_editor.dart';

class ProjectEditorScreen extends ConsumerWidget {
  const ProjectEditorScreen.create({super.key}) : projectId = null;

  const ProjectEditorScreen.edit({super.key, required String this.projectId});

  final String? projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = projectId;
    if (id == null) {
      return const _ProjectEditorBody(details: null);
    }

    final details = ref.watch(projectDetailsProvider(id));
    return details.when(
      loading: () => _EditorFrame(
        title: 'Edit project',
        child: const Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: ScLoadingSkeleton(rows: 5, rowHeight: 76),
        ),
      ),
      error: (error, stackTrace) => _EditorFrame(
        title: 'Edit project',
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ScErrorState(
            title: 'Project could not load',
            message: projectErrorMessage(error),
            onRetry: () => ref.invalidate(projectDetailsProvider(id)),
          ),
        ),
      ),
      data: (value) {
        if (value == null) {
          return _EditorFrame(
            title: 'Edit project',
            child: ScEmptyState(
              icon: Icons.search_off,
              title: 'Project not found',
              message: 'This project may have been deleted.',
              action: ScSecondaryButton(
                label: 'Back to projects',
                expand: false,
                onPressed: () => context.go('/home'),
              ),
            ),
          );
        }
        if (value.project.isArchived) {
          return _EditorFrame(
            title: 'Edit project',
            child: ScEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'This project is archived',
              message: 'Restore it before editing its details.',
              action: ScSecondaryButton(
                label: 'Open project',
                expand: false,
                onPressed: () =>
                    context.pushReplacement('/projects/${value.project.id}'),
              ),
            ),
          );
        }
        return _ProjectEditorBody(details: value);
      },
    );
  }
}

class _EditorFrame extends StatelessWidget {
  const _EditorFrame({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScTopBar(title: title),
            Expanded(child: SingleChildScrollView(child: child)),
          ],
        ),
      ),
    );
  }
}

class _ProjectEditorBody extends ConsumerStatefulWidget {
  const _ProjectEditorBody({required this.details});

  final ProjectDetails? details;

  @override
  ConsumerState<_ProjectEditorBody> createState() => _ProjectEditorBodyState();
}

class _ProjectEditorBodyState extends ConsumerState<_ProjectEditorBody> {
  late final TextEditingController _videoTitle;
  late final TextEditingController _videoDescription;
  late final TextEditingController _thumbnailDescription;
  late List<String> _keywords;
  late ProjectStyle _style;
  late String _customStyle;
  late AspectRatioChoice _aspectRatio;
  late int _quantity;
  late List<ProjectImage> _existing;
  late final Set<String> _removedImageIds = {};
  final List<PendingReference> _pending = [];
  ReferenceCategory _selectedCategory = ReferenceCategory.character;

  String? _contentError;
  String? _quantityError;
  String? _pickError;
  String? _error;
  bool _busy = false;
  int _uploadIndex = 0;
  int _uploadTotal = 0;
  String? _projectId;
  bool _projectCreated = false;
  bool _metadataSaved = false;
  bool _completed = false;

  bool get _isEdit => widget.details != null;
  Project? get _project => widget.details?.project;
  List<ProjectImage> get _keptExisting =>
      _existing.where((image) => !_removedImageIds.contains(image.id)).toList();

  bool get _hasFailedUploads => _pending.any((reference) => reference.isFailed);

  int get _referenceCount => _keptExisting.length + _pending.length;

  @override
  void initState() {
    super.initState();
    final project = _project;
    _videoTitle = TextEditingController(text: project?.videoTitle ?? '');
    _videoDescription = TextEditingController(
      text: project?.videoDescription ?? '',
    );
    _thumbnailDescription = TextEditingController(
      text: project?.thumbnailDescription ?? '',
    );
    _keywords = List<String>.from(project?.keywords ?? const []);
    _style = project?.style ?? ProjectStyle.cinematic;
    _customStyle = project?.customStyleText ?? '';
    _aspectRatio = project?.aspectRatio ?? AspectRatioChoice.landscape;
    _quantity = project?.imageQuantity ?? 1;
    _existing = List<ProjectImage>.from(
      widget.details?.referenceImages ?? const [],
    );
    _projectId = project?.id;
    _projectCreated = project != null;
  }

  @override
  void dispose() {
    _videoTitle.dispose();
    _videoDescription.dispose();
    _thumbnailDescription.dispose();
    super.dispose();
  }

  ProjectInput _buildInput() {
    return ProjectInput(
      videoTitle: _videoTitle.text,
      videoDescription: _videoDescription.text,
      keywords: _keywords,
      thumbnailDescription: _thumbnailDescription.text,
      style: _style,
      customStyleText: _customStyle,
      aspectRatio: _aspectRatio,
      imageQuantity: _quantity,
    );
  }

  bool _validate() {
    final validation = validateProjectInput(
      _buildInput(),
      referenceCount: _referenceCount,
    );
    setState(() {
      _contentError = validation.contentError;
      _quantityError = validation.quantityError;
    });
    return validation.isValid;
  }

  void _removeKeyword(String keyword) {
    setState(() => _keywords.remove(keyword));
  }

  Future<void> _pickReferences() async {
    if (_busy) return;
    if (_referenceCount >= maxReferencesPerProject) {
      setState(() {
        _pickError = 'You can add up to $maxReferencesPerProject references.';
      });
      return;
    }
    setState(() => _pickError = null);
    try {
      final files = await ref.read(imagePickerServiceProvider).pickImages();
      if (!mounted || files.isEmpty) return;
      final errors = <String>[];
      var plannedCount = _referenceCount;
      for (final file in files) {
        if (plannedCount >= maxReferencesPerProject) {
          errors.add('The reference limit is $maxReferencesPerProject.');
          break;
        }
        final validation = validateReferenceFile(file);
        if (validation != null) {
          errors.add(validation);
          continue;
        }
        _pending.add(
          PendingReference(
            id: ref.read(idGeneratorProvider)(),
            file: file,
            category: _selectedCategory,
          ),
        );
        plannedCount++;
      }
      setState(() {
        _pickError = summarizeReferenceErrors(errors);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _pickError = 'The image picker could not be opened. Try again.';
        });
      }
    }
  }

  Future<void> _changePendingCategory(PendingReference reference) async {
    final category = await showScGlassSheet<ReferenceCategory>(
      context: context,
      builder: (sheetContext) => _CategoryPicker(selected: reference.category),
    );
    if (category == null || !mounted) return;
    setState(() => reference.category = category);
  }

  void _removePending(PendingReference reference) {
    if (reference.isBusy || reference.isUploaded) return;
    setState(() => _pending.remove(reference));
  }

  void _toggleExisting(ProjectImage image) {
    if (_busy) return;
    setState(() {
      if (!_removedImageIds.remove(image.id)) {
        _removedImageIds.add(image.id);
      }
    });
  }

  Future<bool> _uploadReferences() async {
    final actions = ref.read(projectActionsProvider);
    final projectId = _projectId;
    if (projectId == null) return false;

    final tasks = _pending
        .where(
          (reference) =>
              reference.state == ReferenceUploadState.pending ||
              reference.state == ReferenceUploadState.failed,
        )
        .toList(growable: false);
    _uploadTotal = tasks.length;
    _uploadIndex = 0;

    for (final task in tasks) {
      if (!mounted) return false;
      setState(() {
        task.state = ReferenceUploadState.uploading;
        task.error = null;
      });
      try {
        final image = await actions.uploadReference(
          projectId: projectId,
          imageId: task.id,
          file: task.file,
          category: task.category,
        );
        if (!mounted) return false;
        setState(() {
          task.state = ReferenceUploadState.uploaded;
          task.uploadedImage = image;
          _uploadIndex++;
        });
      } catch (error) {
        if (!mounted) return false;
        setState(() {
          task.state = ReferenceUploadState.failed;
          task.error = projectErrorMessage(error);
          _uploadIndex++;
        });
      }
    }
    return _pending.every((reference) => reference.isUploaded);
  }

  Future<void> _retrySingle(PendingReference reference) async {
    final projectId = _projectId;
    if (_busy || projectId == null || reference.isBusy) return;
    setState(() {
      reference.state = ReferenceUploadState.uploading;
      reference.error = null;
    });
    try {
      final image = await ref
          .read(projectActionsProvider)
          .uploadReference(
            projectId: projectId,
            imageId: reference.id,
            file: reference.file,
            category: reference.category,
          );
      if (mounted) {
        setState(() {
          reference.state = ReferenceUploadState.uploaded;
          reference.uploadedImage = image;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          reference.state = ReferenceUploadState.failed;
          reference.error = projectErrorMessage(error);
        });
      }
    }
  }

  Future<void> _deleteRemoved() async {
    final actions = ref.read(projectActionsProvider);
    final toRemove = _existing
        .where((image) => _removedImageIds.contains(image.id))
        .toList(growable: false);
    final failures = <String>[];
    for (final image in toRemove) {
      try {
        await actions.deleteImage(image);
        if (!mounted) return;
        setState(() {
          _existing.removeWhere((item) => item.id == image.id);
          _removedImageIds.remove(image.id);
        });
      } catch (error) {
        failures.add(projectErrorMessage(error));
      }
    }
    if (failures.isNotEmpty) {
      throw ProjectFailure(ProjectFailureCode.storage, failures.first);
    }
  }

  Future<Project> _ensureProject(ProjectInput input) async {
    final actions = ref.read(projectActionsProvider);
    if (_isEdit) {
      final project = await actions.updateProject(
        projectId: _projectId!,
        input: input,
      );
      _metadataSaved = true;
      return project;
    }

    final projectId = _projectId ??= ref.read(idGeneratorProvider)();
    final project = await actions.createProject(
      projectId: projectId,
      input: input,
    );
    _projectId = project.id;
    _projectCreated = true;
    return project;
  }

  Future<void> _submit() async {
    if (_busy || _completed) return;
    if (!_isEdit && _projectCreated) {
      // A second tap can arrive before the replacement route is painted. Use
      // the already-created project instead of submitting again.
      if (_hasFailedUploads) {
        await _retryFailed();
      } else {
        _complete();
      }
      return;
    }
    if (!_validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _pickError = null;
    });

    try {
      await _ensureProject(_buildInput());
      if (!mounted) return;
      await _deleteRemoved();
      if (!mounted) return;
      final uploadsComplete = await _uploadReferences();
      if (!mounted) return;

      if (!uploadsComplete) {
        setState(() {
          _error =
              'Some reference images could not be uploaded. Your project '
              'was saved. Retry the failed files or finish without them.';
        });
        return;
      }

      _complete();
    } catch (error) {
      if (mounted) {
        setState(() => _error = projectErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retryFailed() async {
    if (_busy || _projectId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final complete = await _uploadReferences();
      if (!mounted) return;
      if (!complete) {
        setState(() {
          _error = 'Some files still failed. Check your connection and retry.';
        });
        return;
      }
      _complete();
    } catch (error) {
      if (mounted) {
        setState(() => _error = projectErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _complete() {
    if (!mounted || _completed) return;
    _completed = true;
    final projectId = _projectId;
    if (projectId == null) return;
    if (_isEdit) {
      showProjectMessage(context, 'Project updated.');
      context.pop();
      return;
    }
    showProjectMessage(context, 'Project created.');
    context.pushReplacement('/projects/$projectId');
  }

  void _finishWithoutFailures() {
    if (_completed) return;
    final projectId = _projectId;
    if (projectId == null) return;
    _completed = true;
    if (_isEdit) {
      showProjectMessage(
        context,
        'Project updated. Failed uploads were skipped.',
      );
      context.pop();
    } else {
      showProjectMessage(
        context,
        'Project created. Failed uploads were skipped.',
      );
      context.pushReplacement('/projects/$projectId');
    }
  }

  Future<void> _chooseStyle() async {
    if (_busy) return;
    final result = await context.push<StyleSelection>(
      '/style-picker',
      extra: StyleSelection(style: _style, customText: _customStyle),
    );
    if (result == null || !mounted) return;
    setState(() {
      _style = result.style;
      _customStyle = result.customText;
    });
  }

  void _reset() {
    if (_busy || _projectCreated) return;
    setState(() {
      _videoTitle.clear();
      _videoDescription.clear();
      _thumbnailDescription.clear();
      _keywords = [];
      _style = ProjectStyle.cinematic;
      _customStyle = '';
      _aspectRatio = AspectRatioChoice.landscape;
      _quantity = 1;
      _selectedCategory = ReferenceCategory.character;
      _pending.clear();
      _pickError = null;
      _contentError = null;
      _quantityError = null;
      _error = null;
    });
  }

  String get _busyLabel {
    if (!_busy) return '';
    if (_uploadTotal > 0) {
      final current = (_uploadIndex + 1).clamp(1, _uploadTotal);
      return 'Uploading $current of $_uploadTotal…';
    }
    return _isEdit ? 'Saving…' : 'Creating…';
  }

  String get _primaryLabel {
    if (_busy) return _busyLabel.isEmpty ? 'Working…' : _busyLabel;
    if (_hasFailedUploads) return 'Retry failed uploads';
    if (_projectCreated || _metadataSaved) {
      return _isEdit ? 'Save changes' : 'Finish project';
    }
    return _isEdit ? 'Save changes' : 'Create project';
  }

  VoidCallback? get _primaryAction {
    if (_busy || _completed) return null;
    if (_hasFailedUploads) return _retryFailed;
    if (_projectCreated || _metadataSaved) {
      return _isEdit ? _submit : _finishWithoutFailures;
    }
    return _submit;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final title = _isEdit ? 'Edit project' : 'New project';

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              ScTopBar(
                title: title,
                showBack: true,
                centerTitle: true,
                leadingIcon: _isEdit ? Icons.arrow_back : Icons.close,
                onBack: _busy ? () {} : () => context.pop(),
                actions: [
                  if (!_isEdit && !_projectCreated)
                    TextButton(
                      onPressed: _busy ? null : _reset,
                      child: const Text('Reset'),
                    )
                  else
                    const SizedBox(width: 64),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const FormSectionHeader(
                            title: 'Video information',
                            description:
                                'Optional context helps build a better thumbnail '
                                'later. You can change it any time.',
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ScTextField(
                            controller: _videoTitle,
                            hintText: 'Video title (optional)',
                            textInputAction: TextInputAction.next,
                            enabled: !_busy,
                          ),
                          const SizedBox(height: 10),
                          ScMultilineField(
                            controller: _videoDescription,
                            hintText: 'Description (optional)',
                            minLines: 2,
                            maxLines: 4,
                            enabled: !_busy,
                          ),
                          const SizedBox(height: 10),
                          KeywordEditor(
                            keywords: _keywords,
                            enabled: !_busy,
                            onAdd: (raw) => addKeyword(_keywords, raw),
                            onRemove: _removeKeyword,
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          FormSectionHeader(
                            title: 'Reference images',
                            trailing: Text(
                              '$_referenceCount / $maxReferencesPerProject',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            description:
                                'JPG, PNG, WebP or HEIC up to 25 MB each. '
                                'Nothing uploads until you create or save the project.',
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ReferenceCategoryPicker(
                            selected: _selectedCategory,
                            enabled: !_busy,
                            onChanged: (category) =>
                                setState(() => _selectedCategory = category),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ScSecondaryButton(
                            label: 'Add reference images',
                            icon: Icons.add_photo_alternate_outlined,
                            onPressed: _busy ? null : _pickReferences,
                          ),
                          if (_pickError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _pickError!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          ProjectReferenceEditor(
                            existing: _existing,
                            removedImageIds: _removedImageIds,
                            pending: _pending,
                            enabled: !_busy,
                            onToggleExistingRemoved: _toggleExisting,
                            onRemovePending: _removePending,
                            onChangePendingCategory: _changePendingCategory,
                            onRetryPending: _projectId == null
                                ? null
                                : _retrySingle,
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          const FormSectionHeader(
                            title: 'Describe your thumbnail',
                            trailing: OptionalBadge(),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ScMultilineField(
                            controller: _thumbnailDescription,
                            hintText: 'Describe the scene, composition or visual idea…',
                            minLines: 3,
                            maxLines: 6,
                            enabled: !_busy,
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          const FormSectionHeader(
                            title: 'Generation preferences',
                            description:
                                'These preferences are used when you generate '
                                'thumbnails for this project.',
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _PreferenceLabel('Image quantity'),
                          const SizedBox(height: 8),
                          ScSegmentedControl(
                            segments: const ['1X', '2X', '3X', '4X', '5X'],
                            selectedIndex: _quantity - 1,
                            enabled: !_busy,
                            onChanged: (index) =>
                                setState(() => _quantity = index + 1),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _PreferenceLabel('Aspect ratio'),
                          const SizedBox(height: 8),
                          ScSegmentedControl(
                            segments: AspectRatioChoice.values
                                .map((choice) => choice.label)
                                .toList(growable: false),
                            selectedIndex: AspectRatioChoice.values.indexOf(
                              _aspectRatio,
                            ),
                            enabled: !_busy,
                            onChanged: (index) => setState(
                              () => _aspectRatio =
                                  AspectRatioChoice.values[index],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _PreferenceLabel('Visual style'),
                          const SizedBox(height: 8),
                          StyleSummaryField(
                            style: _style,
                            customText: _customStyle,
                            enabled: !_busy,
                            onTap: _chooseStyle,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          if (_contentError != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _contentError!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.error,
                              ),
                            ),
                          ],
                          if (_quantityError != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              _quantityError!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.error,
                              ),
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 14),
                            ScErrorState(
                              title: 'Could not complete this action',
                              message: _error!,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          ScPrimaryButton(
                            label: _primaryLabel,
                            loading: _busy,
                            onPressed: _primaryAction,
                          ),
                          if (_hasFailedUploads) ...[
                            const SizedBox(height: 10),
                            ScSecondaryButton(
                              label: 'Finish without failed images',
                              onPressed: _busy ? null : _finishWithoutFailures,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreferenceLabel extends StatelessWidget {
  const _PreferenceLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Text(
      label,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: colors.onSurfaceVariant),
    );
  }
}

class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({required this.selected});

  final ReferenceCategory selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Text(
            'Image category',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (final category in ReferenceCategory.values)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => Navigator.of(context).pop(category),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        category.label,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                    if (category == selected)
                      Icon(Icons.check, size: 20, color: colors.onSurface),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
