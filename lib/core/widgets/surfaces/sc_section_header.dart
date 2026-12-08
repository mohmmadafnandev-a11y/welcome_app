import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

class ScSectionHeader extends StatelessWidget {
  const ScSectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (trailing != null)
          DefaultTextStyle.merge(
            style: TextStyle(color: colors.onSurfaceVariant),
            child: trailing!,
          ),
      ],
    );
  }
}
