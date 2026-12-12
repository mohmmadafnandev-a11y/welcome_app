import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

class ScMultilineField extends StatelessWidget {
  const ScMultilineField({
    super.key,
    this.controller,
    this.label,
    this.hintText,
    this.onChanged,
    this.minLines = 4,
    this.maxLines = 6,
    this.errorText,
    this.enabled = true,
    this.maxLength,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final int minLines;
  final int maxLines;
  final String? errorText;
  final bool enabled;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;

    return TextField(
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      maxLength: maxLength,
      onChanged: onChanged,
      enabled: enabled,
      style: Theme.of(context).textTheme.bodyLarge,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        errorText: errorText,
        alignLabelWithHint: true,
        filled: true,
        fillColor: colors.surfaceLow,
        labelStyle: TextStyle(color: colors.onSurfaceVariant),
        hintStyle: TextStyle(
          color: colors.onSurfaceVariant.withValues(alpha: 0.8),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadii.allMd,
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.allMd,
          borderSide: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.8),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.allMd,
          borderSide: BorderSide(color: colors.onSurface, width: 1.4),
        ),
      ),
    );
  }
}
