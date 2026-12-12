import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'glass_surface.dart';

/// Shows a glass bottom sheet. Caller supplies the sheet content.
Future<T?> showScGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    // The floating shell navigation lives outside the tab navigator, so a
    // sheet pushed there would paint underneath it and lose taps where they
    // overlap. Root navigation keeps sheets above the whole shell.
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (sheetContext) {
      final colors = sheetContext.scColors;
      final media = MediaQuery.of(sheetContext);
      return Padding(
        padding: EdgeInsets.only(
          left: 12,
          right: 12,
          bottom: 12 + media.viewPadding.bottom + media.viewInsets.bottom,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: GlassSurface(
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colors.outlineVariant.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                builder(sheetContext),
              ],
            ),
          ),
        ),
      );
    },
  );
}
