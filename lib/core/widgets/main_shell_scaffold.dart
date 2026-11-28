import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';

/// Persistent bottom navigation shell styled with per-tab module palettes.
/// Uses minHeight so Android font scaling never triggers vertical overflows.
class MainShellScaffold extends StatelessWidget {
  const MainShellScaffold({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final activeIndex = navigationShell.currentIndex;

    final activePalette = switch (activeIndex) {
      1 => AppTheme.vaultPalette(brightness),
      2 => AppTheme.moneyPalette(brightness),
      3 => AppTheme.tasksPalette(brightness),
      _ => AppTheme.homePalette(brightness),
    };

    final destinations = [
      (
        label: 'Home',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
        palette: AppTheme.homePalette(brightness),
      ),
      (
        label: 'Vault',
        icon: Icons.folder_outlined,
        selectedIcon: Icons.folder,
        palette: AppTheme.vaultPalette(brightness),
      ),
      (
        label: 'Money',
        icon: Icons.currency_rupee,
        selectedIcon: Icons.currency_rupee,
        palette: AppTheme.moneyPalette(brightness),
      ),
      (
        label: 'Tasks',
        icon: Icons.check_circle_outline,
        selectedIcon: Icons.check_circle,
        palette: AppTheme.tasksPalette(brightness),
      ),
    ];

    final navBg = Theme.of(context).colorScheme.surfaceContainerLowest;
    final inactiveColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Material(
        color: navBg,
        child: SafeArea(
          top: false,
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: activePalette.outlineVariant),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                for (var i = 0; i < destinations.length; i++)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _onDestinationSelected(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: i == activeIndex
                                    ? destinations[i].palette.container
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Icon(
                                i == activeIndex
                                    ? destinations[i].selectedIcon
                                    : destinations[i].icon,
                                size: 20,
                                color: i == activeIndex
                                    ? destinations[i].palette.primary
                                    : inactiveColor,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              destinations[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontWeight: i == activeIndex
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: i == activeIndex
                                        ? destinations[i].palette.primary
                                        : inactiveColor,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
