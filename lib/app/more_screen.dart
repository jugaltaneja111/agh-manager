import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/formatters.dart';
import 'providers.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    final connection = ref.watch(activeConnectionProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: EdgeInsets.only(
          top: 8,
          bottom: 8 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Card(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: ListTile(
              leading: CircleAvatar(
                child: Icon(
                  connection.value == null ? Icons.cloud_off : Icons.cloud_done,
                ),
              ),
              title: Text(profile?.name ?? 'No server selected'),
              subtitle: Text(
                profile == null
                    ? 'Add a server profile to get started'
                    : '${profile.subtitle}${profile.lastVersion == null ? '' : ' · ${profile.lastVersion}'}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/profiles'),
            ),
          ),
          if (connection.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: LinearProgressIndicator(),
            ),
          if (connection.hasError)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                'Last connection attempt failed. Open the dashboard for details.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          _Tile(
            icon: Icons.dns_outlined,
            title: 'DNS settings',
            subtitle: 'Upstreams, cache, blocking mode, rate limit',
            onTap: () => context.push('/dashboard/dns'),
          ),
          _Tile(
            icon: Icons.tune,
            title: 'Statistics settings',
            subtitle: 'Retention interval, ignored domains',
            onTap: () => context.push('/stats/settings'),
          ),
          _Tile(
            icon: Icons.receipt_long_outlined,
            title: 'Query log settings',
            subtitle: 'Retention, anonymisation, ignored domains',
            onTap: () => context.push('/querylog/settings'),
          ),
          _Tile(
            icon: Icons.alt_route,
            title: 'DNS rewrites',
            subtitle: 'Rewrite rules and settings',
            onTap: () => context.push('/rewrites'),
          ),
          _Tile(
            icon: Icons.shield_outlined,
            title: 'Security',
            subtitle: 'Safe browsing, parental control, safe search, services',
            onTap: () => context.push('/security'),
          ),
          _Tile(
            icon: Icons.router_outlined,
            title: 'DHCP server',
            subtitle: 'Status, leases and configuration',
            onTap: () => context.push('/dhcp'),
          ),
          _Tile(
            icon: Icons.lock_outline,
            title: 'Encryption',
            subtitle: 'HTTPS, DoT, DoQ, DNSCrypt, Apple profiles',
            onTap: () => context.push('/tls'),
          ),
          _Tile(
            icon: Icons.monitor_heart_outlined,
            title: 'Health center',
            subtitle: 'Outstanding issues on this server',
            onTap: () => context.push('/health'),
          ),
          _Tile(
            icon: Icons.settings_outlined,
            title: 'App settings',
            subtitle: 'Theme, refresh intervals, server profile',
            onTap: () => context.push('/settings'),
          ),
          _Tile(
            icon: Icons.info_outline,
            title: 'About AGH Manager',
            subtitle: 'Version, links and build information',
            onTap: () => context.push('/about'),
          ),
          if (profile?.lastConnectedAt != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Text(
                'Last connected ${formatRelative(profile!.lastConnectedAt)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
