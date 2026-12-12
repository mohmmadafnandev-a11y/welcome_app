import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'glass_surface.dart';

/// Shows a compact glass dialog. Caller supplies the dialog content.
Future<T?> showScGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: GlassSurface(
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: builder(dialogContext),
          ),
        ),
      );
    },
  );
}
