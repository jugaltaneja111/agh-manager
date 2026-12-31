import 'dart:ui';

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
      // The page scrolls underneath the floating tab bar.
      extendBody: true,
      body: Builder(
        builder: (context) {
          // Scaffold reports the bar's height as bottom padding only. Mirror
          // it into viewPadding so the pages' floating action buttons clear
          // the bar as well.
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              viewPadding: media.viewPadding.copyWith(
                bottom: media.padding.bottom,
              ),
            ),
            child: child,
          );
        },
      ),
      bottomNavigationBar: _GlassTabBar(
        selectedIndex: index,
        onSelect: (value) => _onSelect(context, value),
        icons: _icons,
        selectedIcons: _selectedIcons,
        labels: _labels,
      ),
    );
  }
}

/// A floating, frosted-glass tab bar: a translucent pill that blurs whatever
/// scrolls behind it.
class _GlassTabBar extends StatelessWidget {
  const _GlassTabBar({
    required this.selectedIndex,
    required this.onSelect,
    required this.icons,
    required this.selectedIcons,
    required this.labels,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<IconData> icons;
  final List<IconData> selectedIcons;
  final List<String> labels;

  static const double _height = 64;
  static const double _radius = 32;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final rim = Colors.white.withValues(alpha: dark ? 0.14 : 0.6);

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_radius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: _height,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_radius),
                border: Border.all(color: rim),
                // Brighter at the top edge, like light catching glass.
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    scheme.surfaceContainerHighest.withValues(
                      alpha: dark ? 0.62 : 0.72,
                    ),
                    scheme.surfaceContainer.withValues(
                      alpha: dark ? 0.48 : 0.58,
                    ),
                  ],
                ),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: _GlassTab(
                        icon: i == selectedIndex ? selectedIcons[i] : icons[i],
                        label: labels[i],
                        selected: i == selectedIndex,
                        onTap: () => onSelect(i),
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

class _GlassTab extends StatelessWidget {
  const _GlassTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            color: selected
                ? scheme.primary.withValues(alpha: 0.16)
                : Colors.transparent,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                // The bar has a fixed height, so large display sizes must
                // not grow the label past it.
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.15),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: color,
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
