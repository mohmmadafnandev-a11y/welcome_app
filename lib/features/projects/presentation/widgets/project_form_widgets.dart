import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/inputs/sc_text_field.dart';
import '../../domain/project_preferences.dart';

/// Editable keyword chips with a field that adds on submit or button tap.
class KeywordEditor extends StatefulWidget {
  const KeywordEditor({
    super.key,
    required this.keywords,
    required this.onAdd,
    required this.onRemove,
    this.enabled = true,
  });

  final List<String> keywords;
  final String? Function(String) onAdd;
  final ValueChanged<String> onRemove;
  final bool enabled;

  @override
  State<KeywordEditor> createState() => _KeywordEditorState();
}

class _KeywordEditorState extends State<KeywordEditor> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = widget.onAdd(_controller.text);
    setState(() => _error = error);
    if (error == null) _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ScTextField(
          controller: _controller,
          hintText: 'Keywords (optional) — e.g. desk setup, studio',
          textInputAction: TextInputAction.done,
          enabled: widget.enabled,
          errorText: _error,
          onSubmitted: (_) => _submit(),
          suffix: IconButton(
            onPressed: widget.enabled ? _submit : null,
            tooltip: 'Add keyword',
            icon: const Icon(Icons.add, size: 20),
          ),
        ),
        if (widget.keywords.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final keyword in widget.keywords)
                _KeywordChip(
                  label: keyword,
                  onRemove: widget.enabled
                      ? () => widget.onRemove(keyword)
                      : null,
                  colors: colors,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _KeywordChip extends StatelessWidget {
  const _KeywordChip({
    required this.label,
    required this.onRemove,
    required this.colors,
  });

  final String label;
  final VoidCallback? onRemove;
  final ScColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 6, 4, 6),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: AppRadii.pill,
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (onRemove != null) ...[
            const SizedBox(width: 2),
            Semantics(
              button: true,
              label: 'Remove keyword $label',
              child: InkWell(
                onTap: onRemove,
                customBorder: const CircleBorder(),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(
                    Icons.close,
                    size: 14,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Selectable pill used for style, category and compact preferences.
class ScChoicePill extends StatelessWidget {
  const ScChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final foreground = !enabled
        ? colors.onSurfaceVariant
        : selected
        ? colors.onPrimary
        : colors.onSurface;

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: Material(
        color: selected ? colors.primary : colors.surfaceHigh,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.pill,
          side: BorderSide(
            color: selected
                ? colors.primary
                : colors.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact summary of the current style, opening the full picker on tap.
class StyleSummaryField extends StatelessWidget {
  const StyleSummaryField({
    super.key,
    required this.style,
    required this.customText,
    required this.onTap,
    this.enabled = true,
  });

  final ProjectStyle style;
  final String customText;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    final definition = style.definition;
    final custom = customText.trim();
    final description = switch (style) {
      ProjectStyle.custom =>
        custom.isEmpty ? 'Describe your own visual direction.' : custom,
      ProjectStyle.aiRecommended =>
        'The planner picks the most suitable of the 24 styles.',
      _ => definition?.description ?? '',
    };
    final name = style == ProjectStyle.custom && custom.isNotEmpty
        ? 'Custom'
        : style.label;

    return Semantics(
      button: true,
      label: 'Visual style: $name. Change style',
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: AppRadii.allMd,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceLow,
            borderRadius: AppRadii.allMd,
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (definition?.previewAsset != null)
                ClipRRect(
                  borderRadius: AppRadii.allSm,
                  child: SizedBox(
                    width: 72,
                    height: 41,
                    child: Image.asset(
                      definition!.previewAsset!,
                      fit: BoxFit.cover,
                      cacheWidth: 216,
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
                    color: colors.surfaceHigh,
                    borderRadius: AppRadii.allSm,
                  ),
                  child: Icon(
                    style == ProjectStyle.custom
                        ? Icons.edit_outlined
                        : style == ProjectStyle.aiRecommended
                        ? Icons.auto_awesome_outlined
                        : definition?.icon ?? Icons.category_outlined,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 3),
                    Text(
                      description,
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
                Icons.chevron_right,
                size: 20,
                color: enabled
                    ? colors.onSurfaceVariant
                    : colors.outlineVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReferenceCategoryPicker extends StatelessWidget {
  const ReferenceCategoryPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });

  final ReferenceCategory selected;
  final ValueChanged<ReferenceCategory> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Category for new images',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final category in ReferenceCategory.values)
              ScChoicePill(
                label: category.label,
                selected: category == selected,
                enabled: enabled,
                onTap: () => onChanged(category),
              ),
          ],
        ),
      ],
    );
  }
}

/// Shared form section label with an optional trailing badge.
class FormSectionHeader extends StatelessWidget {
  const FormSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.description,
  });

  final String title;
  final Widget? trailing;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
        if (description != null) ...[
          const SizedBox(height: 6),
          Text(
            description!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.45,
            ),
          ),
        ],
      ],
    );
  }
}

class OptionalBadge extends StatelessWidget {
  const OptionalBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceHigh,
        borderRadius: AppRadii.pill,
      ),
      child: Text(
        'Optional',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: colors.onSurfaceVariant),
      ),
    );
  }
}

/// Result helper so pickers can report a batch of rejected files compactly.
String? summarizeReferenceErrors(List<String> errors) {
  if (errors.isEmpty) return null;
  if (errors.length == 1) return errors.first;
  return '${errors.first} ${errors.length - 1} more file(s) were skipped.';
}
