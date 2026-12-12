import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../motion/sc_motion.dart';
import 'glass_surface.dart';

class GlassNavDestination {
  const GlassNavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Floating three-item navigation bar with the StillCraft glass material.
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onDestinationSelected,
    this.destinations = defaultDestinations,
  });

  static const defaultDestinations = <GlassNavDestination>[
    GlassNavDestination(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    GlassNavDestination(
      label: 'Gallery',
      icon: Icons.photo_library_outlined,
      selectedIcon: Icons.photo_library_rounded,
    ),
    GlassNavDestination(
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
  ];

  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<GlassNavDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final colors = context.scColors;

    // Height must shrink-wrap: as a Scaffold bottomNavigationBar this widget
    // receives loose full-height constraints, and an expanding Center would
    // make the transparent bar cover the whole screen (blocking taps and
    // pushing floating SnackBars off screen).
    return Semantics(
      container: true,
      label: 'Main navigation',
      child: Align(
        alignment: Alignment.center,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: GlassSurface(
              borderRadius: const BorderRadius.all(Radius.circular(36)),
              padding: const EdgeInsets.all(6),
              child: SizedBox(
                height: 64,
                child: Row(
                  children: [
                    for (var i = 0; i < destinations.length; i++)
                      Expanded(
                        child: _NavItem(
                          destination: destinations[i],
                          selected: i == currentIndex,
                          onTap: () {
                            if (i == currentIndex) {
                              return;
                            }
                            HapticFeedback.selectionClick();
                            onDestinationSelected(i);
                          },
                          colors: colors,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
    required this.colors,
  });

  final GlassNavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final ScColors colors;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? colors.onSurface : colors.onSurfaceVariant;
    final background = selected
        ? colors.onSurface.withValues(alpha: 0.09)
        : Colors.transparent;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: AnimatedContainer(
          duration: ScMotion.resolve(context, ScMotion.standard),
          curve: ScMotion.enter,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: selected
                  ? colors.onSurface.withValues(alpha: 0.08)
                  : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSwitcher(
                duration: ScMotion.resolve(
                  context,
                  ScMotion.fast + ScMotion.fast,
                ),
                switchInCurve: ScMotion.enter,
                switchOutCurve: ScMotion.exit,
                child: Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  key: ValueKey(selected),
                  size: 22,
                  color: foreground,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.tabular(
                  Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: foreground,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
