import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/buttons/sc_icon_button.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/buttons/sc_secondary_button.dart';
import '../../../core/widgets/inputs/sc_multiline_field.dart';
import '../../../core/widgets/layout/sc_top_bar.dart';
import '../../../core/widgets/selection/sc_segmented_control.dart';
import '../../../core/widgets/states/sc_empty_state.dart';
import '../../../core/widgets/states/sc_error_state.dart';
import '../../../core/widgets/states/sc_loading_indicator.dart';
import '../../projects/application/project_providers.dart';
import '../../projects/data/project_failures.dart';
import '../../projects/domain/project_image.dart';
import '../../projects/domain/reference_file.dart';
import '../../projects/domain/project_validation.dart';
import '../../projects/presentation/widgets/project_menu.dart';
import '../application/generation_providers.dart';
import '../application/image_export_service.dart';
import '../application/mask_renderer.dart';
import '../data/generation_failures.dart';

class ImageEditorScreen extends ConsumerWidget {
  const ImageEditorScreen({super.key, required this.imageId});

  final String imageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = ref.watch(projectImageProvider(imageId));
    return image.when(
      loading: () => const Scaffold(
        body: SafeArea(child: ScLoadingView(label: 'Preparing editor')),
      ),
      error: (error, stackTrace) => Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const ScTopBar(title: 'Edit thumbnail'),
              Expanded(
                child: ScErrorState(
                  title: 'Thumbnail could not load',
                  message: projectErrorMessage(error),
                  onRetry: () => ref.invalidate(projectImageProvider(imageId)),
                ),
              ),
            ],
          ),
        ),
      ),
      data: (value) {
        if (value == null) {
          return Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  const ScTopBar(title: 'Edit thumbnail'),
                  Expanded(
                    child: ScEmptyState(
                      icon: Icons.image_not_supported_outlined,
                      title: 'Thumbnail not found',
                      message: 'It may have been deleted from another session.',
                      action: ScSecondaryButton(
                        label: 'Back',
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
        return _EditorBody(image: value);
      },
    );
  }
}

class _EditorBody extends ConsumerStatefulWidget {
  const _EditorBody({required this.image});

  final ProjectImage image;

  @override
  ConsumerState<_EditorBody> createState() => _EditorBodyState();
}

class _EditorBodyState extends ConsumerState<_EditorBody> {
  final TextEditingController _instruction = TextEditingController();
  final TransformationController _transform = TransformationController();
  final List<MaskStroke> _strokes = [];
  final List<MaskStroke> _redo = [];

  MaskStroke? _active;
  ui.Image? _preview;
  Size? _sourceSize;
  String? _loadError;
  bool _loading = true;
  bool _busy = false;
  bool _moveTool = false;
  double _brush = 28;
  ReferenceFile? _replacement;

  ProjectImage get image => widget.image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _instruction.dispose();
    _transform.dispose();
    _preview?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final service = ref.read(imageExportServiceProvider);
      final bytes = await service.loadStorageImage(image.storagePath);
      final decoded = await decodeSourceImage(bytes);
      if (!mounted) {
        decoded.image.dispose();
        return;
      }
      setState(() {
        _preview = decoded.image;
        _sourceSize = decoded.size;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = exportErrorMessage(error);
      });
    }
  }

  void _startStroke(Offset local, Size canvas) {
    if (canvas.width <= 0) return;
    setState(() {
      _active = MaskStroke(
        points: [normalizePoint(local, canvas)],
        width: (_brush / canvas.width).clamp(0.002, 0.25),
      );
    });
  }

  void _extendStroke(Offset local, Size canvas) {
    final active = _active;
    if (active == null) return;
    setState(() {
      _active = active.copyWith(
        points: [...active.points, normalizePoint(local, canvas)],
      );
    });
  }

  void _endStroke() {
    final active = _active;
    if (active == null) return;
    setState(() {
      _strokes.add(active);
      _active = null;
      _redo.clear();
    });
  }

  void _undoStroke() {
    if (_strokes.isEmpty) return;
    setState(() => _redo.add(_strokes.removeLast()));
  }

  void _redoStroke() {
    if (_redo.isEmpty) return;
    setState(() => _strokes.add(_redo.removeLast()));
  }

  void _clearStrokes() {
    if (_strokes.isEmpty && _active == null) return;
    setState(() {
      _strokes.clear();
      _active = null;
      _redo.clear();
    });
  }

  Future<void> _pickReplacement() async {
    try {
      final files = await ref.read(imagePickerServiceProvider).pickImages();
      if (!mounted || files.isEmpty) return;
      final file = files.first;
      final validation = validateReferenceFile(file);
      if (validation != null) {
        showProjectMessage(context, validation, error: true);
        return;
      }
      final mime = canonicalReferenceMimeType(
        mimeType: file.mimeType,
        name: file.name,
      );
      if (!const {'image/png', 'image/jpeg', 'image/webp'}.contains(mime)) {
        showProjectMessage(
          context,
          'Choose a PNG, JPEG or WebP replacement image.',
          error: true,
        );
        return;
      }
      setState(() => _replacement = file);
    } catch (error) {
      if (mounted) {
        showProjectMessage(
          context,
          'The replacement image could not be picked. Try again.',
          error: true,
        );
      }
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final instruction = _instruction.text.trim();
    if (instruction.length < 5) {
      showProjectMessage(
        context,
        'Describe the change in at least 5 characters.',
        error: true,
      );
      return;
    }
    if (instruction.length > 500) {
      showProjectMessage(
        context,
        'Keep the instruction under 500 characters.',
        error: true,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final size = _sourceSize;
      Uint8List? maskPng;
      if (_strokes.isNotEmpty && size != null) {
        maskPng = await renderMaskPng(imageSize: size, strokes: _strokes);
      }
      Uint8List? replacementBytes;
      String? replacementMime;
      final replacement = _replacement;
      if (replacement != null) {
        replacementBytes = await replacement.readBytes();
        if (!appearsToBeImageBytes(replacementBytes)) {
          throw const GenerationFailure(
            GenerationFailureCode.validation,
            'The replacement image is not a readable PNG, JPEG or WebP file.',
          );
        }
        replacementMime = canonicalReferenceMimeType(
          mimeType: replacement.mimeType,
          name: replacement.name,
        );
      }

      final jobId = ref.read(idGeneratorProvider)();
      final clientRequestId = ref.read(idGeneratorProvider)();
      final view = await ref
          .read(generationActionsProvider)
          .edit(
            image: image,
            instruction: instruction,
            editId: '$jobId-edit',
            jobId: jobId,
            clientRequestId: clientRequestId,
            maskPng: maskPng,
            replacementBytes: replacementBytes,
            replacementMime: replacementMime,
          );
      if (!mounted) return;
      context.pushReplacement('/edits/${view.job.id}');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showProjectMessage(
        context,
        error is GenerationFailure
            ? error.message
            : generationErrorMessage(error),
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (image.projectArchived == true) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const ScTopBar(title: 'Edit thumbnail'),
              Expanded(
                child: ScEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Project is archived',
                  message:
                      'Restore this project before editing its thumbnails.',
                  action: ScSecondaryButton(
                    label: 'Open project',
                    expand: false,
                    onPressed: () =>
                        context.push('/projects/${image.projectId}'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScTopBar(title: 'Edit thumbnail'),
            Expanded(
              child: _loading
                  ? const ScLoadingView(label: 'Loading image')
                  : _loadError != null
                  ? ScErrorState(
                      title: 'Image could not load',
                      message: _loadError!,
                      onRetry: () {
                        setState(() {
                          _loading = true;
                          _loadError = null;
                        });
                        _load();
                      },
                    )
                  : _form(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Select a region, describe the change, and add a replacement '
                'reference if it helps.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _Canvas(
                preview: _preview!,
                strokes: _strokes,
                active: _active,
                moveTool: _moveTool,
                transform: _transform,
                onStart: _startStroke,
                onUpdate: _extendStroke,
                onEnd: _endStroke,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 180,
                    child: ScSegmentedControl(
                      segments: const ['Draw', 'Move'],
                      selectedIndex: _moveTool ? 1 : 0,
                      enabled: !_busy,
                      onChanged: (index) =>
                          setState(() => _moveTool = index == 1),
                    ),
                  ),
                  ScIconButton(
                    icon: Icons.undo,
                    tooltip: 'Undo stroke',
                    onPressed: _strokes.isEmpty ? null : _undoStroke,
                  ),
                  ScIconButton(
                    icon: Icons.redo,
                    tooltip: 'Redo stroke',
                    onPressed: _redo.isEmpty ? null : _redoStroke,
                  ),
                  ScIconButton(
                    icon: Icons.layers_clear_outlined,
                    tooltip: 'Clear selection',
                    onPressed: _strokes.isEmpty ? null : _clearStrokes,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.brush_outlined,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  Expanded(
                    child: Slider(
                      value: _brush,
                      min: 8,
                      max: 72,
                      divisions: 16,
                      label: '${_brush.round()} px',
                      onChanged: (value) => setState(() => _brush = value),
                    ),
                  ),
                  Text(
                    '${_brush.round()} px',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              ScMultilineField(
                controller: _instruction,
                maxLength: 500,
                minLines: 3,
                maxLines: 6,
                enabled: !_busy,
                label: 'What should change?',
                hintText: 'Replace the background with a stormy harbour, keep the face and jacket unchanged.',
              ),
              const SizedBox(height: AppSpacing.sm),
              _ReplacementPicker(
                file: _replacement,
                onPick: _pickReplacement,
                onRemove: () => setState(() => _replacement = null),
              ),
              const SizedBox(height: AppSpacing.md),
              _Notice(
                icon: Icons.info_outline,
                title: 'How this edit runs',
                text: _strokes.isEmpty
                    ? 'The configured image model applies your instruction to '
                          'the whole image and keeps the original file.'
                    : 'Your selection is saved as a mask in the edit history. '
                          'The configured model (Qwen-Image-Edit) does not '
                          'document mask or inpainting support, so the edit is '
                          'applied to the whole image rather than pretending '
                          'to replace only the selection.',
              ),
              const SizedBox(height: AppSpacing.md),
              ScPrimaryButton(
                label: _busy ? 'Starting edit…' : 'Apply edit',
                icon: Icons.auto_fix_high,
                loading: _busy,
                onPressed: _submit,
              ),
              const SizedBox(height: 8),
              Text(
                'AI edits create a new image. The original is never '
                'overwritten, and completed edits appear in History.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Canvas extends StatelessWidget {
  const _Canvas({
    required this.preview,
    required this.strokes,
    required this.active,
    required this.moveTool,
    required this.transform,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
  });

  final ui.Image preview;
  final List<MaskStroke> strokes;
  final MaskStroke? active;
  final bool moveTool;
  final TransformationController transform;
  final void Function(Offset local, Size canvas) onStart;
  final void Function(Offset local, Size canvas) onUpdate;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final ratio = preview.width / preview.height;
    return LayoutBuilder(
      builder: (context, constraints) {
        var width = constraints.maxWidth;
        var height = width / ratio;
        final maxHeight = MediaQuery.sizeOf(context).height * 0.44;
        if (height > maxHeight) {
          height = maxHeight;
          width = height * ratio;
        }
        final canvasSize = Size(width, height);
        return Container(
          decoration: BoxDecoration(
            color: colors.surfaceLow,
            borderRadius: AppRadii.allMd,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: height,
            child: Center(
              child: SizedBox(
                width: width,
                height: height,
                child: InteractiveViewer(
                  transformationController: transform,
                  constrained: false,
                  panEnabled: moveTool,
                  scaleEnabled: true,
                  minScale: 1,
                  maxScale: 4,
                  alignment: Alignment.center,
                  child: SizedBox(
                    width: canvasSize.width,
                    height: canvasSize.height,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: moveTool
                          ? null
                          : (details) =>
                                onStart(details.localPosition, canvasSize),
                      onPanUpdate: moveTool
                          ? null
                          : (details) =>
                                onUpdate(details.localPosition, canvasSize),
                      onPanEnd: moveTool ? null : (_) => onEnd(),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          RawImage(image: preview, fit: BoxFit.contain),
                          CustomPaint(
                            painter: MaskPainter(
                              strokes: strokes,
                              activeStroke: active,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ReplacementPicker extends StatelessWidget {
  const _ReplacementPicker({
    required this.file,
    required this.onPick,
    required this.onRemove,
  });

  final ReferenceFile? file;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    if (file == null) {
      return ScSecondaryButton(
        label: 'Add replacement reference',
        icon: Icons.add_photo_alternate_outlined,
        onPressed: onPick,
      );
    }
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceLow,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.image_outlined, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              file!.safeName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
          IconButton(
            tooltip: 'Remove replacement',
            onPressed: onRemove,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceLow,
        borderRadius: AppRadii.allMd,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: colors.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.labelLarge),
                const SizedBox(height: 3),
                Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
