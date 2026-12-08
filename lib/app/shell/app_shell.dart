import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/glass/glass_nav_bar.dart';
import '../../features/gallery/presentation/gallery_shell_screen.dart';
import '../../features/home/presentation/home_shell_screen.dart';
import '../../features/settings/presentation/settings_shell_screen.dart';
import '../router/app_routes.dart';

/// The app shell: keeps each tab alive in an IndexedStack and floats the glass
/// navigation above the content.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SafeArea(
          top: false,
          child: GlassNavBar(
            currentIndex: navigationShell.currentIndex,
            onDestinationSelected: (index) {
              navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              );
            },
          ),
        ),
      ),
    );
  }
}

final _homeBranch = StatefulShellBranch(
  routes: [
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => const HomeShellScreen(),
    ),
  ],
);

final _galleryBranch = StatefulShellBranch(
  routes: [
    GoRoute(
      path: AppRoutes.gallery,
      builder: (context, state) => const GalleryShellScreen(),
    ),
  ],
);

final _settingsBranch = StatefulShellBranch(
  routes: [
    GoRoute(
      path: AppRoutes.settings,
      builder: (context, state) => const SettingsShellScreen(),
    ),
  ],
);

GoRouter createAppRouter({String initialLocation = AppRoutes.home}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [_homeBranch, _galleryBranch, _settingsBranch],
      ),
    ],
    errorBuilder: (context, state) => const _RouteErrorScreen(),
  );
}

/// One router per ProviderScope, so tests get isolated navigation state.
final routerProvider = Provider<GoRouter>((ref) => createAppRouter());

class _RouteErrorScreen extends StatelessWidget {
  const _RouteErrorScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Text(
          'This screen does not exist.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    );
  }
}
