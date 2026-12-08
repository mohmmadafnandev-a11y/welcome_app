import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

class ScSearchField extends StatelessWidget {
  const ScSearchField({
    super.key,
    this.controller,
    this.hintText = 'Search',
    this.onChanged,
  });

  final TextEditingController? controller;
  final String hintText;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;

    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(
          color: colors.onSurfaceVariant.withValues(alpha: 0.8),
        ),
        prefixIcon: Icon(
          Icons.search,
          size: 20,
          color: colors.onSurfaceVariant,
        ),
        filled: true,
        fillColor: colors.surfaceLow,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadii.allMd,
          borderSide: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.8),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.allMd,
          borderSide: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.8),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.allMd,
          borderSide: BorderSide(color: colors.onSurface, width: 1.2),
        ),
      ),
    );
  }
}
