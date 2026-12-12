import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../theme/app_colors.dart';

/// Quiet in-app top bar used by project, archive and legal surfaces.
class ScTopBar extends StatelessWidget {
  const ScTopBar({
    super.key,
    required this.title,
    this.showBack = true,
    this.onBack,
    this.actions = const [],
    this.leadingIcon = Icons.arrow_back,
    this.centerTitle = false,
  });

  final String title;
  final bool showBack;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final IconData leadingIcon;
  final bool centerTitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            if (showBack)
              IconButton(
                onPressed: onBack ?? () => context.pop(),
                tooltip: leadingIcon == Icons.close ? 'Close' : 'Back',
                icon: Icon(leadingIcon, size: 22),
                color: colors.onSurface,
              )
            else
              const SizedBox(width: 48),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: centerTitle ? TextAlign.center : TextAlign.start,
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ),
            Row(mainAxisSize: MainAxisSize.min, children: actions),
          ],
        ),
      ),
    );
  }
}
