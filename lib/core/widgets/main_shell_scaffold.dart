import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';

/// Persistent bottom navigation shell styled cleanly with Charcoal + Champagne tokens.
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
    final t = context.tokens;
    final activeIndex = navigationShell.currentIndex;

    const destinations = [
      (
        label: 'Home',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
      ),
      (
        label: 'Vault',
        icon: Icons.folder_outlined,
        selectedIcon: Icons.folder_rounded,
      ),
      (
        label: 'Finances',
        icon: Icons.currency_rupee_rounded,
        selectedIcon: Icons.currency_rupee_rounded,
      ),
      (
        label: 'Tasks',
        icon: Icons.check_circle_outline_rounded,
        selectedIcon: Icons.check_circle_rounded,
      ),
    ];

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Material(
        color: t.surface,
        child: SafeArea(
          top: false,
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: t.border),
              ),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 6,
            ),
            child: Row(
              children: [
                for (var i = 0; i < destinations.length; i++)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.button),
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
                                horizontal: AppSpacing.lg,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: i == activeIndex
                                    ? t.selected
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.card,
                                ),
                              ),
                              child: Icon(
                                i == activeIndex
                                    ? destinations[i].selectedIcon
                                    : destinations[i].icon,
                                size: 20,
                                color: i == activeIndex
                                    ? t.primary
                                    : t.textSecondary,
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
                                        ? t.primary
                                        : t.textSecondary,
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
