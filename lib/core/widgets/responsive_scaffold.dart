import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import 'offline_status_banner.dart';
import 'sync_status_badge.dart';

/// Primary navigation destination descriptor.
class _NavDestinationSpec {
  const _NavDestinationSpec({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const List<_NavDestinationSpec> _destinations = <_NavDestinationSpec>[
  _NavDestinationSpec(
    label: 'Dashboard',
    icon: Icons.grid_view_outlined,
    selectedIcon: Icons.grid_view_rounded,
  ),
  _NavDestinationSpec(
    label: 'Patients',
    icon: Icons.people_outline_rounded,
    selectedIcon: Icons.people_rounded,
  ),
  _NavDestinationSpec(
    label: 'Cases',
    icon: Icons.assignment_outlined,
    selectedIcon: Icons.assignment_rounded,
  ),
  _NavDestinationSpec(
    label: 'Templates',
    icon: Icons.straighten_outlined,
    selectedIcon: Icons.straighten_rounded,
  ),
  _NavDestinationSpec(
    label: 'Settings',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
  ),
];

/// Adaptive phone/tablet shell hosting the 5 primary sections.
class ResponsiveScaffold extends StatelessWidget {
  const ResponsiveScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final bool useRail = width >= 600;
    final bool extendRail = width >= 1024;
    final ThemeData theme = Theme.of(context);

    if (!useRail) {
      return Scaffold(
        body: navigationShell,
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: theme.colorScheme.outline)),
          ),
          child: NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _onDestinationSelected,
            destinations:
                _destinations
                    .map(
                      (d) => NavigationDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selectedIcon),
                        label: d.label,
                      ),
                    )
                    .toList(),
          ),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                right: BorderSide(color: theme.colorScheme.outline),
              ),
            ),
            child: SafeArea(
              right: false,
              child: SizedBox(
                width: extendRail ? 236 : 80,
                child: Column(
                  crossAxisAlignment:
                      extendRail
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                  children: <Widget>[
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        extendRail ? 18 : 12,
                        18,
                        extendRail ? 16 : 12,
                        14,
                      ),
                      child: Row(
                        mainAxisAlignment:
                            extendRail
                                ? MainAxisAlignment.start
                                : MainAxisAlignment.center,
                        children: <Widget>[
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.accessibility_new_rounded,
                              color: theme.colorScheme.onPrimary,
                              size: 20,
                            ),
                          ),
                          if (extendRail) ...<Widget>[
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    AppConstants.appName,
                                    style: theme.textTheme.titleMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    'Clinical workstation',
                                    style: theme.textTheme.bodySmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    Expanded(
                      child: NavigationRail(
                        extended: extendRail,
                        minExtendedWidth: 228,
                        selectedIndex: navigationShell.currentIndex,
                        onDestinationSelected: _onDestinationSelected,
                        labelType:
                            extendRail
                                ? NavigationRailLabelType.none
                                : NavigationRailLabelType.selected,
                        destinations:
                            _destinations
                                .map(
                                  (d) => NavigationRailDestination(
                                    icon: Icon(d.icon),
                                    selectedIcon: Icon(d.selectedIcon),
                                    label: Text(d.label),
                                  ),
                                )
                                .toList(),
                      ),
                    ),
                    if (extendRail) ...<Widget>[
                      const Divider(height: 1),
                      const Padding(
                        padding: EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            OfflineStatusBanner(expanded: true),
                            SizedBox(height: 8),
                            SyncStatusBadge(),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: navigationShell),
        ],
      ),
    );
  }
}
