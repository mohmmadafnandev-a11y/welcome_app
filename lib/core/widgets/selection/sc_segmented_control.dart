import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../glass/glass_surface.dart';
import '../../glass/glass_tokens.dart';
import '../../motion/sc_motion.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Two-or-more segment selector with a restrained glass track.
///
/// The inline glass uses the reduced quality so scrolling past it never pays
/// for full-strength blur on low-end devices.
class ScSegmentedControl extends StatelessWidget {
  const ScSegmentedControl({
    super.key,
    required this.segments,
    required this.selectedIndex,
    required this.onChanged,
    this.enabled = true,
  });

  final List<String> segments;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;
    final textTheme = Theme.of(context).textTheme;
    final duration = ScMotion.resolve(context, ScMotion.standard);

    return GlassSurface(
      borderRadius: const BorderRadius.all(Radius.circular(28)),
      padding: const EdgeInsets.all(4),
      quality: GlassQuality.reduced,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            for (var i = 0; i < segments.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == selectedIndex,
                  enabled: enabled,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: enabled
                          ? () {
                              if (i == selectedIndex) return;
                              HapticFeedback.selectionClick();
                              onChanged(i);
                            }
                          : null,
                      borderRadius: BorderRadius.circular(24),
                      child: AnimatedContainer(
                        duration: duration,
                        curve: ScMotion.emphasized,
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
                              color: !enabled
                                  ? colors.onSurfaceVariant.withValues(
                                      alpha: 0.6,
                                    )
                                  : i == selectedIndex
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
              ),
          ],
        ),
      ),
    );
  }
}
