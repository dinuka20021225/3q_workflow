import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../provider/home_data_provider.dart';
import 'navigation_pages/home_page.dart';

class MainPage extends StatelessWidget {
  const MainPage({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    (
      label: 'Home',
      icon: Icons.space_dashboard_outlined,
      selected: Icons.space_dashboard_rounded,
    ),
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
        if (session.isUnassigned)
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
                border: Border(top: BorderSide(color: colors.outlineVariant)),
              ),
              child: NavigationBar(
                height: 70,
                surfaceTintColor: Colors.transparent,
                indicatorColor: colors.secondaryContainer,
                animationDuration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                selectedIndex: selected,
                onDestinationSelected: navigate,
                destinations: [
                  for (final item in _destinations)
                    NavigationDestination(
                      icon: Icon(item.icon, color: colors.onSurfaceVariant),
                      selectedIcon: Icon(item.selected, color: colors.primary),
                      label: item.label,
                    ),
                ],
              ),
            ),
    );
  }
}
