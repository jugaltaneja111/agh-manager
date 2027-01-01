import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/clients/access_screen.dart';
import '../features/clients/client_edit_screen.dart';
import '../features/clients/clients_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/dhcp/dhcp_screen.dart';
import '../features/dns/dns_settings_screen.dart';
import '../features/filtering/check_host_screen.dart';
import '../features/filtering/filtering_screen.dart';
import '../features/filtering/rules_editor_screen.dart';
import '../features/health/health_screen.dart';
import '../features/profiles/profile_edit_screen.dart';
import '../features/profiles/profiles_screen.dart';
import '../features/querylog/querylog_screen.dart';
import '../features/querylog/querylog_settings_screen.dart';
import '../features/rewrites/rewrite_settings_screen.dart';
import '../features/rewrites/rewrites_screen.dart';
import '../features/security/blocked_services_screen.dart';
import '../features/security/security_screen.dart';
import '../features/settings/about_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/stats_settings_screen.dart';
import '../features/tls/tls_screen.dart';
import 'more_screen.dart';
import 'providers.dart';
import 'route_extra.dart';
import 'shell.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    redirect: (context, state) {
      final profiles = ref.read(profilesProvider);
      final location = state.matchedLocation;
      // With no server saved, only the profile list and the add/edit form are
      // reachable (the form lives at /profiles/edit, so match the prefix).
      if (profiles.isEmpty && !location.startsWith('/profiles')) {
        return '/profiles';
      }
      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/',
            name: 'dashboard',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/querylog',
            name: 'querylog',
            builder: (context, state) => const QueryLogScreen(),
          ),
          GoRoute(
            path: '/filtering',
            name: 'filtering',
            builder: (context, state) => const FilteringScreen(),
          ),
          GoRoute(
            path: '/clients',
            name: 'clients',
            builder: (context, state) => const ClientsScreen(),
          ),
          GoRoute(
            path: '/more',
            name: 'more',
            builder: (context, state) => const MoreScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/profiles',
        name: 'profiles',
        builder: (context, state) => const ProfilesScreen(),
      ),
      GoRoute(
        path: '/profiles/edit',
        name: 'profile-edit',
        builder: (context, state) =>
            ProfileEditScreen(profile: serverProfileFromExtra(state.extra)),
      ),
      GoRoute(
        path: '/dashboard/dns',
        name: 'dns-settings',
        builder: (context, state) => const DnsSettingsScreen(),
      ),
      GoRoute(
        path: '/querylog/settings',
        name: 'querylog-settings',
        builder: (context, state) => const QueryLogSettingsScreen(),
      ),
      GoRoute(
        path: '/stats/settings',
        name: 'stats-settings',
        builder: (context, state) => const StatsSettingsScreen(),
      ),
      GoRoute(
        path: '/filtering/rules',
        name: 'filtering-rules',
        builder: (context, state) => const RulesEditorScreen(),
      ),
      GoRoute(
        path: '/filtering/check',
        name: 'filtering-check',
        builder: (context, state) => const CheckHostScreen(),
      ),
      GoRoute(
        path: '/clients/edit',
        name: 'client-edit',
        builder: (context, state) =>
            ClientEditScreen(client: clientFromExtra(state.extra)),
      ),
      GoRoute(
        path: '/clients/access',
        name: 'clients-access',
        builder: (context, state) => const AccessScreen(),
      ),
      GoRoute(
        path: '/rewrites',
        name: 'rewrites',
        builder: (context, state) => const RewritesScreen(),
      ),
      GoRoute(
        path: '/rewrites/settings',
        name: 'rewrites-settings',
        builder: (context, state) => const RewriteSettingsScreen(),
      ),
      GoRoute(
        path: '/security',
        name: 'security',
        builder: (context, state) => const SecurityScreen(),
      ),
      GoRoute(
        path: '/security/blocked-services',
        name: 'blocked-services',
        builder: (context, state) => const BlockedServicesScreen(),
      ),
      GoRoute(
        path: '/dhcp',
        name: 'dhcp',
        builder: (context, state) => const DhcpScreen(),
      ),
      GoRoute(
        path: '/tls',
        name: 'tls',
        builder: (context, state) => const TlsScreen(),
      ),
      GoRoute(
        path: '/health',
        name: 'health',
        builder: (context, state) => const HealthScreen(),
      ),
      GoRoute(
        path: '/settings',
        name: 'settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/about',
        name: 'about',
        builder: (context, state) => const AboutScreen(),
      ),
    ],
  );
  // Redirect only cares whether any server exists. Refreshing on every
  // profile edit re-serializes the editor route and used to crash it.
  ref.listen(profilesProvider, (previous, next) {
    final wasEmpty = previous == null || previous.isEmpty;
    if (wasEmpty != next.isEmpty) router.refresh();
  });
  return router;
});
