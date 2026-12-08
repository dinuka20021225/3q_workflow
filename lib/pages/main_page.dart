import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../provider/home_data_provider.dart';
import 'navigation_pages/home_page.dart';

class MainPage extends StatelessWidget {
  const MainPage({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    (label: 'Home', icon: Icons.home_outlined, selected: Icons.home_rounded),
    (
      label: 'Projects',
      icon: Icons.folder_outlined,
      selected: Icons.folder_rounded,
    ),
    (
      label: 'Create',
      icon: Icons.add_circle_outline,
      selected: Icons.add_circle_rounded,
    ),
    (label: 'Today', icon: Icons.today_outlined, selected: Icons.today_rounded),
    (
      label: 'People',
      icon: Icons.groups_outlined,
      selected: Icons.groups_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    if (session.workspace != null &&
        !session.isOwner &&
        session.departmentId == null &&
        !session.isUnassigned) {
      return const HomePage();
    }
    final selected = switch (navigationShell.currentIndex) {
      3 => 1,
      5 => 3,
      final index => index,
    };
    void navigate(int index) =>
        navigationShell.goBranch(index == 3 ? 5 : index);
    final colors = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 1020;
    final content = Column(
      children: [
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: navigationShell,
            ),
          ),
        ),
        if (session.isUnassigned && selected != 0)
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Text(
              'Department assignment pending',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
    return Scaffold(
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  extended: true,
                  minExtendedWidth: 176,
                  selectedIndex: selected,
                  onDestinationSelected: navigate,
                  indicatorColor: colors.secondaryContainer,
                  destinations: [
                    for (final item in _destinations)
                      NavigationRailDestination(
                        icon: Icon(item.icon),
                        selectedIcon: Icon(
                          item.selected,
                          color: colors.primary,
                        ),
                        label: Text(item.label),
                      ),
                  ],
                ),
                VerticalDivider(width: 1, color: colors.outlineVariant),
                Expanded(child: content),
              ],
            )
          : content,
      bottomNavigationBar: wide
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: colors.outlineVariant.withValues(alpha: 0.48),
                  ),
                ),
              ),
              child: NavigationBar(
                height: 65,
                backgroundColor: colors.surface,
                surfaceTintColor: Colors.transparent,
                indicatorColor: Colors.transparent,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
                animationDuration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                selectedIndex: selected,
                onDestinationSelected: navigate,
                destinations: [
                  for (final item in _destinations)
                    NavigationDestination(
                      icon: _WorkspaceDestination(
                        icon: item.icon,
                        label: item.label,
                      ),
                      selectedIcon: _WorkspaceDestination(
                        icon: item.selected,
                        label: item.label,
                        selected: true,
                      ),
                      label: item.label,
                    ),
                ],
              ),
            ),
    );
  }
}

class _WorkspaceDestination extends StatelessWidget {
  const _WorkspaceDestination({
    required this.icon,
    required this.label,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = selected
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: SizedBox(
          width: 66,
          height: 54,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected
                  ? theme.brightness == Brightness.dark
                        ? colors.primaryContainer
                        : const Color(0xFFD9F3E8)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 22, color: foreground),
                  const SizedBox(height: 2),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: foreground,
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
