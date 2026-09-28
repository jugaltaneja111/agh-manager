import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/breakpoints.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const String _dashboard = '/';
  static const String _queryLog = '/querylog';
  static const String _filtering = '/filtering';
  static const String _clients = '/clients';
  static const String _more = '/more';

  static const List<String> _paths = [
    _dashboard,
    _queryLog,
    _filtering,
    _clients,
    _more,
  ];

  static const List<String> _labels = [
    'Dashboard',
    'Query log',
    'Filtering',
    'Clients',
    'More',
  ];

  static const List<IconData> _icons = [
    Icons.space_dashboard_outlined,
    Icons.receipt_long_outlined,
    Icons.filter_alt_outlined,
    Icons.devices_other_outlined,
    Icons.more_horiz,
  ];

  static const List<IconData> _selectedIcons = [
    Icons.space_dashboard,
    Icons.receipt_long,
    Icons.filter_alt,
    Icons.devices_other,
    Icons.more_horiz,
  ];

  int get _selectedIndex {
    for (var index = 0; index < _paths.length; index++) {
      final path = _paths[index];
      if (path == _dashboard) {
        if (location == _dashboard) return index;
        continue;
      }
      if (location == path || location.startsWith('$path/')) return index;
    }
    return 0;
  }

  void _onSelect(BuildContext context, int index) {
    final path = _paths[index];
    if (location == path) return;
    context.go(path);
  }

  @override
  Widget build(BuildContext context) {
    final index = _selectedIndex;

    if (context.isTablet) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: index,
              extended: context.isWide,
              labelType: context.isWide
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              onDestinationSelected: (value) => _onSelect(context, value),
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Icon(Icons.security, size: 28),
              ),
              destinations: [
                for (var i = 0; i < _paths.length; i++)
                  NavigationRailDestination(
                    icon: Icon(_icons[i]),
                    selectedIcon: Icon(_selectedIcons[i]),
                    label: Text(_labels[i]),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => _onSelect(context, value),
        destinations: [
          for (var i = 0; i < _paths.length; i++)
            NavigationDestination(
              icon: Icon(_icons[i]),
              selectedIcon: Icon(_selectedIcons[i]),
              label: _labels[i],
            ),
        ],
      ),
    );
  }
}
