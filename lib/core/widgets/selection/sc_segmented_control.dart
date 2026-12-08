import 'package:flutter/material.dart';

import '../../glass/glass_surface.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Two-or-more segment selector with a restrained glass track.
class ScSegmentedControl extends StatelessWidget {
  const ScSegmentedControl({
    super.key,
    required this.segments,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> segments;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final textTheme = Theme.of(context).textTheme;

    return GlassSurface(
      borderRadius: const BorderRadius.all(Radius.circular(28)),
      padding: const EdgeInsets.all(4),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            for (var i = 0; i < segments.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == selectedIndex,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == selectedIndex
                            ? colors.onSurface.withValues(alpha: 0.10)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: i == selectedIndex
                              ? colors.onSurface.withValues(alpha: 0.10)
                              : Colors.transparent,
                        ),
                      ),
                      child: Text(
                        segments[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabular(
                          textTheme.labelLarge!.copyWith(
                            color: i == selectedIndex
                                ? colors.onSurface
                                : colors.onSurfaceVariant,
                            fontWeight: i == selectedIndex
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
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
}
