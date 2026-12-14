import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/widgets/buttons/sc_primary_button.dart';
import '../../../core/widgets/inputs/sc_multiline_field.dart';
import '../../../core/widgets/inputs/sc_text_field.dart';
import '../../../core/widgets/layout/sc_top_bar.dart';
import '../../projects/domain/project_preferences.dart';
import '../domain/style_selection.dart';
import '../domain/thumbnail_style.dart';

/// Full-screen, searchable picker for the 24 reference styles plus the three
/// selection modes. Returns a [StyleSelection] through `context.pop`.
class StylePickerScreen extends StatefulWidget {
  const StylePickerScreen({super.key, this.initial});

  final StyleSelection? initial;

  @override
  State<StylePickerScreen> createState() => _StylePickerScreenState();
}

class _StylePickerScreenState extends State<StylePickerScreen> {
  final _search = TextEditingController();
  final _custom = TextEditingController();
  final _customFocus = FocusNode();

  late ProjectStyle _style;
  StyleCategory? _category;
  String _query = '';
  String? _customError;
  String? _randomMessage;

  bool get _customMode => _style == ProjectStyle.custom;

  @override
  void initState() {
    super.initState();
    _style = widget.initial?.style ?? ProjectStyle.aiRecommended;
    _custom.text = widget.initial?.customText ?? '';
  }

  @override
  void dispose() {
    _search.dispose();
    _custom.dispose();
    _customFocus.dispose();
    super.dispose();
  }

  void _select(ProjectStyle style) {
    setState(() {
      _style = style;
      _customError = null;
      _randomMessage = null;
    });
  }

  void _selectCustom() {
    setState(() {
      _style = ProjectStyle.custom;
      _randomMessage = null;
      _customError = null;
    });
    _customFocus.requestFocus();
  }

  void _pickRandom() {
    final chosen =
        ProjectStyle.presets[Random().nextInt(ProjectStyle.presets.length)];
    setState(() {
      _style = chosen;
      _randomMessage = 'Random picked ${chosen.label}.';
      _customError = null;
    });
  }

  void _submit() {
    if (_customMode) {
      final error = validateCustomStyle(_custom.text);
      if (error != null) {
        setState(() => _customError = error);
        return;
      }
    }
    context.pop(
      StyleSelection(
        style: _style,
        customText: _customMode ? _custom.text.trim() : '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final results = searchThumbnailStyles(_query, category: _category);

    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            ScTopBar(
              title: 'Visual style',
              actions: [
                TextButton(onPressed: _submit, child: const Text('Use')),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: ScTextField(
                controller: _search,
                hintText: 'Search styles',
                prefixIcon: Icons.search,
                textInputAction: TextInputAction.search,
                suffix: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            const SizedBox(height: 12),
            _ModeRow(
              style: _style,
              onAi: () => _select(ProjectStyle.aiRecommended),
              onRandom: _pickRandom,
              onCustom: _selectCustom,
            ),
            if (_randomMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: _Notice(icon: Icons.shuffle, message: _randomMessage!),
              ),
            if (_style == ProjectStyle.aiRecommended)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: _Notice(
                  icon: Icons.auto_awesome_outlined,
                  message:
                      'The planner analyses your title, description, keywords '
                      'and references, then picks one of the 24 styles.',
                ),
              ),
            if (_customMode)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ScMultilineField(
                      controller: _custom,
                      label: 'Your custom direction',
                      hintText: 'e.g. soft pastel paper-cut illustration',
                      minLines: 2,
                      maxLines: 4,
                      maxLength: maxCustomStyleLength,
                      errorText: _customError,
                      onChanged: (_) {
                        if (_customError != null) {
                          setState(() => _customError = null);
                        }
                      },
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            _CategoryRow(
              selected: _category,
              onSelected: (value) => setState(() => _category = value),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: results.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'No style matches “${_query.trim()}”.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      itemCount: results.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final style = results[index];
                        return _StyleTile(
                          style: style,
                          selected: style.id == _style.storageValue,
                          enabled: true,
                          onTap: () {
                            for (final preset in ProjectStyle.presets) {
                              if (preset.storageValue == style.id) {
                                _select(preset);
                                break;
                              }
                            }
                          },
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: ScPrimaryButton(
                label: _customMode ? 'Use custom style' : 'Use this style',
                onPressed: _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeRow extends StatelessWidget {
  const _ModeRow({
    required this.style,
    required this.onAi,
    required this.onRandom,
    required this.onCustom,
  });

  final ProjectStyle style;
  final VoidCallback onAi;
  final VoidCallback onRandom;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          _ModeChip(
            icon: Icons.auto_awesome_outlined,
            label: 'AI Recommended',
            selected: style == ProjectStyle.aiRecommended,
            onTap: onAi,
          ),
          const SizedBox(width: 8),
          _ModeChip(
            icon: Icons.shuffle,
            label: 'Random',
            selected: false,
            onTap: onRandom,
          ),
          const SizedBox(width: 8),
          _ModeChip(
            icon: Icons.edit_outlined,
            label: 'Custom',
            selected: style == ProjectStyle.custom,
            onTap: onCustom,
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.pill,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? colors.onSurface : colors.surfaceHigh,
            borderRadius: AppRadii.pill,
            border: Border.all(
              color: selected
                  ? colors.onSurface
                  : colors.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? colors.canvas : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: selected ? colors.canvas : colors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.selected, required this.onSelected});

  final StyleCategory? selected;
  final ValueChanged<StyleCategory?> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final items = <(String, StyleCategory?)>[
      ('All', null),
      for (final category in StyleCategory.values) (category.label, category),
    ];
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (label, value) = items[index];
          final active = selected == value;
          return InkWell(
            onTap: () => onSelected(value),
            borderRadius: AppRadii.pill,
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: active ? colors.surfaceHighest : Colors.transparent,
                borderRadius: AppRadii.pill,
                border: Border.all(
                  color: active
                      ? colors.outline
                      : colors.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: active ? colors.onSurface : colors.onSurfaceVariant,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceLow,
        borderRadius: AppRadii.allSm,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: colors.onSurfaceVariant),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _StyleTile extends StatelessWidget {
  const _StyleTile({
    required this.style,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final ThumbnailStyle style;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '${style.name}. ${style.description}',
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: AppRadii.allMd,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? colors.surfaceHigh : colors.surfaceLow,
            borderRadius: AppRadii.allMd,
            border: Border.all(
              color: selected
                  ? colors.onSurface
                  : colors.outlineVariant.withValues(alpha: 0.45),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (style.previewAsset != null)
                ClipRRect(
                  borderRadius: AppRadii.allSm,
                  child: SizedBox(
                    width: 76,
                    height: 43,
                    child: Image.asset(
                      style.previewAsset!,
                      fit: BoxFit.cover,
                      cacheWidth: 228,
                      excludeFromSemantics: true,
                    ),
                  ),
                )
              else
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.surfaceHighest,
                    borderRadius: AppRadii.allSm,
                  ),
                  child: Icon(
                    style.icon,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(style.name, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 3),
                    Text(
                      style.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 20,
                color: selected ? colors.onSurface : colors.outlineVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
