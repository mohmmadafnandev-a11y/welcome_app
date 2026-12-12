import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../core/scroll/sc_scroll_behavior.dart';
import '../core/theme/theme_mode_controller.dart';
import 'router/app_router.dart';

class StillCraftApp extends ConsumerWidget {
  const StillCraftApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'StillCraft',
      debugShowCheckedModeBanner: false,
      theme: scTheme(Brightness.light),
      darkTheme: scTheme(Brightness.dark),
      themeMode: themeMode,
      themeAnimationDuration: const Duration(milliseconds: 220),
      themeAnimationCurve: Curves.easeOutCubic,
      scrollBehavior: const ScScrollBehavior(),
      routerConfig: router,
      builder: (context, child) {
        // Keep the system text scale but never let it collapse the layout.
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 1.0,
              maxScaleFactor: 1.3,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
