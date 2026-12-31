import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';
import '../querylog/querylog_controller.dart';
import 'charts.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _schedule();
      _refresh();
    } else {
      _timer?.cancel();
    }
  }

  void _schedule() {
    _timer?.cancel();
    final interval = ref.read(settingsProvider).dashboardRefresh;
    if (interval <= Duration.zero) return;
    _timer = Timer.periodic(interval, (_) => _refresh());
  }

  void _refresh() {
    ref.invalidate(statusProvider);
    ref.invalidate(statsProvider);
    ref.invalidate(dnsConfigProvider);
    ref.invalidate(versionCheckProvider);
  }

  Future<void> _refreshAndWait() async {
    _refresh();
    await Future.wait([
      _settle(ref.read(statusProvider.future)),
      _settle(ref.read(statsProvider.future)),
      _settle(ref.read(dnsConfigProvider.future)),
      _settle(ref.read(versionCheckProvider.future)),
    ]);
  }

  Future<void> _settle(Future<dynamic> future) async {
    try {
      await future;
    } catch (_) {
      // RefreshIndicator must complete even when a provider fails; AsyncView
      // keeps the previous data and surfaces the error.
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<Duration>(
      settingsProvider.select((settings) => settings.dashboardRefresh),
      (previous, next) => _schedule(),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Health center',
            onPressed: () => context.push('/health'),
            icon: const Icon(Icons.monitor_heart_outlined),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              switch (value) {
                case 'dns':
                  context.push('/dashboard/dns');
                case 'stats':
                  context.push('/stats/settings');
                case 'log':
                  context.push('/querylog/settings');
                case 'cache':
                  await _clearCache(context, ref);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'cache', child: Text('Clear DNS cache')),
              PopupMenuItem(value: 'dns', child: Text('DNS settings')),
              PopupMenuItem(value: 'stats', child: Text('Statistics settings')),
              PopupMenuItem(value: 'log', child: Text('Query log settings')),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshAndWait,
        child: ListView(
          padding: EdgeInsets.only(
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: const [
            _StatusCard(),
            _StatsSection(),
            _ServerCard(),
            _UpdateCard(),
          ],
        ),
      ),
    );
  }

  Future<void> _clearCache(BuildContext context, WidgetRef ref) async {
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.global.clearCache();
      if (!context.mounted) return;
      showMessage(context, 'DNS cache cleared.');
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnack(context, error);
    }
  }
}

class _StatusCard extends ConsumerWidget {
  const _StatusCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(statusProvider);
    return AsyncView<ServerStatus>(
      value: status,
      onRetry: () => ref.invalidate(statusProvider),
      builder: (context, data) => _ProtectionCard(status: data),
    );
  }
}

class _ProtectionCard extends ConsumerWidget {
  const _ProtectionCard({required this.status});

  final ServerStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dnsConfig = ref.watch(dnsConfigProvider).value;
    final remaining = _remainingPause(dnsConfig, status);
    final enabled = status.protectionEnabled;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  enabled ? Icons.shield : Icons.shield_outlined,
                  size: 32,
                  color: enabled
                      ? theme.colorScheme.primary
                      : theme.colorScheme.error,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Wrap, not Row: on narrow phones or large display
                      // sizes the pill must be able to flow onto a second
                      // line.
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Protection',
                            style: theme.textTheme.titleMedium,
                          ),
                          if (!status.running)
                            const StatusPill(label: 'stopped', ok: false),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          enabled
                              ? 'Enabled'
                              : (status.protectionPaused && remaining != null
                                    ? 'Paused for ${formatDurationShort(remaining)}'
                                    : 'Disabled'),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: enabled,
                  onChanged: (value) =>
                      _setProtection(context, ref, enabled: value),
                ),
              ],
            ),
            if (enabled)
              PopupMenuButton<int>(
                tooltip: 'Pause protection',
                onSelected: (milliseconds) => _setProtection(
                  context,
                  ref,
                  enabled: false,
                  duration: milliseconds,
                ),
                itemBuilder: (context) => [
                  for (final duration in SetProtectionRequest.pauseDurations)
                    PopupMenuItem(
                      value: duration,
                      child: Text(
                        'Pause for ${SetProtectionRequest.describePause(duration)}',
                      ),
                    ),
                ],
                // The button only supplies the look; the menu handles taps.
                child: IgnorePointer(
                  child: TextButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.pause),
                    label: const Text('Pause protection'),
                  ),
                ),
              )
            else
              const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Duration? _remainingPause(DnsConfig? config, ServerStatus status) {
    final until = config?.protectionDisabledUntil;
    if (until != null && until.isAfter(DateTime.now())) {
      return until.difference(DateTime.now());
    }
    if (status.protectionDisabledDuration > 0) {
      return Duration(milliseconds: status.protectionDisabledDuration);
    }
    return null;
  }

  Future<void> _setProtection(
    BuildContext context,
    WidgetRef ref, {
    required bool enabled,
    int? duration,
  }) async {
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.global.setProtection(
        SetProtectionRequest(enabled: enabled, duration: duration),
      );
      ref.invalidate(statusProvider);
      ref.invalidate(dnsConfigProvider);
      if (!context.mounted) return;
      showMessage(
        context,
        enabled
            ? 'Protection enabled.'
            : (duration == null
                  ? 'Protection disabled.'
                  : 'Protection paused for ${SetProtectionRequest.describePause(duration)}.'),
      );
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnack(context, error);
    }
  }
}

class _StatsSection extends ConsumerWidget {
  const _StatsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(statsProvider);
    final hours = ref.watch(dashboardHoursProvider);

    return AsyncView<Stats>(
      value: stats,
      onRetry: () => ref.invalidate(statsProvider),
      builder: (context, data) => Column(
        children: [
          SectionCard(
            title: 'Statistics',
            subtitle: 'Last $hours hours',
            trailing: DropdownButton<int>(
              value: StatsSettings.dashboardHoursOptions.contains(hours)
                  ? hours
                  : StatsSettings.dashboardHoursOptions.last,
              underline: const SizedBox.shrink(),
              items: [
                for (final option in StatsSettings.dashboardHoursOptions)
                  DropdownMenuItem(
                    value: option,
                    child: Text(option == 1 ? '1 hour' : '$option hours'),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                ref.read(settingsProvider.notifier).setDashboardHours(value);
              },
            ),
            children: [
              _StatGrid(
                children: [
                  _StatTile(
                    icon: Icons.dns_outlined,
                    label: 'DNS queries',
                    value: formatCompactCount(data.numDnsQueries),
                    onTap: () => _openQueryLog(context, ref),
                  ),
                  _StatTile(
                    icon: Icons.block,
                    label: 'Blocked',
                    value: formatCompactCount(data.numBlockedTotal),
                    onTap: () => _openQueryLog(
                      context,
                      ref,
                      FilteringReasons.blockedReasons,
                    ),
                  ),
                  _StatTile(
                    icon: Icons.percent,
                    label: 'Blocked ratio',
                    value: formatPercent(data.blockedRatio),
                    onTap: () => _openQueryLog(
                      context,
                      ref,
                      FilteringReasons.blockedReasons,
                    ),
                  ),
                  _StatTile(
                    icon: Icons.speed,
                    label: 'Avg processing',
                    value: formatProcessingTime(data.avgProcessingTime),
                    onTap: () => _openQueryLog(context, ref),
                  ),
                  _StatTile(
                    icon: Icons.shield_outlined,
                    label: 'Safe browsing',
                    value: formatCompactCount(data.numReplacedSafebrowsing),
                    onTap: () => _openQueryLog(context, ref, const [
                      FilteringReasons.filteredSafeBrowsing,
                    ]),
                  ),
                  _StatTile(
                    icon: Icons.family_restroom,
                    label: 'Parental',
                    value: formatCompactCount(data.numReplacedParental),
                    onTap: () => _openQueryLog(context, ref, const [
                      FilteringReasons.filteredParental,
                    ]),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Queries (blue) and blocked requests (red) over time',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              QueriesBarChart(
                queries: data.dnsQueries,
                blocked: data.blockedFiltering,
              ),
            ],
          ),
          SectionCard(
            title: 'Top clients',
            subtitle: 'Clients with the most requests',
            children: [TopBreakdownChart(data: data.topClients, maxItems: 6)],
          ),
          SectionCard(
            title: 'Top queried domains',
            children: [
              _TopDomainList(
                data: data.topQueriedDomains,
                color: Theme.of(context).colorScheme.primary,
              ),
            ],
          ),
          SectionCard(
            title: 'Top blocked domains',
            children: [
              _TopDomainList(
                data: data.topBlockedDomains,
                color: Theme.of(context).colorScheme.error,
              ),
            ],
          ),
          SectionCard(
            title: 'Upstreams',
            subtitle: 'Responses per upstream server',
            children: [
              _TopDomainList(
                data: data.topUpstreamsResponses,
                color: Theme.of(context).colorScheme.tertiary,
                emptyLabel: 'No upstream information available',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens the query log filtered to [reasons] (all queries when empty).
void _openQueryLog(
  BuildContext context,
  WidgetRef ref, [
  List<String> reasons = const [],
]) {
  ref.read(queryLogControllerProvider.notifier).presetFilter(reasons: reasons);
  context.go('/querylog');
}

/// Lays tiles out in equal columns that fill the card: two on phones, three
/// on wider screens, whatever the device's display size setting.
class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.children});

  final List<Widget> children;

  static const double _spacing = 12;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 3 : 2;
        final width =
            (constraints.maxWidth - _spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: _spacing,
          runSpacing: _spacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: theme.colorScheme.primary),
                  const Spacer(),
                  if (onTap != null)
                    Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: theme.textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                label,
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopDomainList extends StatelessWidget {
  const _TopDomainList({
    required this.data,
    required this.color,
    this.emptyLabel = 'Nothing recorded yet',
  });

  final Map<String, num> data;
  final Color color;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final entries = data.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(emptyLabel, style: Theme.of(context).textTheme.bodySmall),
      );
    }
    final max = entries.first.value.toDouble();
    return Column(
      children: [
        for (final entry in entries.take(10))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        displayDomain(entry.key),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      formatCompactCount(entry.value),
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: max <= 0 ? 0 : entry.value / max,
                    minHeight: 4,
                    color: color,
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Server details. Shows nothing until the status has loaded: the protection
/// card at the top of the screen already reports loading and errors.
class _ServerCard extends ConsumerWidget {
  const _ServerCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(statusProvider).value;
    if (status == null) return const SizedBox.shrink();

    return SectionCard(
      title: 'AdGuard Home ${status.version}',
      subtitle: status.running
          ? 'DNS server is running'
          : 'DNS server is stopped',
      trailing: StatusPill(
        label: status.running ? 'running' : 'stopped',
        ok: status.running,
      ),
      children: [
        InfoRow(
          label: 'DNS addresses',
          value: status.dnsAddresses.isEmpty
              ? 'unknown'
              : status.dnsAddresses.join(', '),
        ),
        InfoRow(label: 'DNS port', value: '${status.dnsPort}'),
        InfoRow(
          label: 'Uptime',
          value: status.startTime == null
              ? 'unknown'
              : formatDurationShort(
                  DateTime.now().difference(status.startTime!),
                ),
        ),
      ],
    );
  }
}

class _UpdateCard extends ConsumerWidget {
  const _UpdateCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(versionCheckProvider);
    return AsyncView<VersionInfo>(
      value: version,
      onRetry: () => ref.invalidate(versionCheckProvider),
      builder: (context, data) {
        if (!data.hasUpdate) {
          return SectionCard(
            title: 'Software update',
            subtitle: data.disabled
                ? 'Update checks are disabled on this server'
                : 'This server is up to date',
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => ref.invalidate(versionCheckProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Check again'),
                ),
              ),
            ],
          );
        }

        return SectionCard(
          title: 'Update available: ${data.newVersion}',
          subtitle: data.announcement,
          trailing: const StatusPill(label: 'update'),
          children: [
            if (data.canAutoupdate)
              FilledButton.icon(
                onPressed: () => _beginUpdate(context, ref),
                icon: const Icon(Icons.system_update_alt),
                label: const Text('Install update'),
              )
            else
              const Text(
                'This installation cannot update itself. Use your package '
                'manager or container image to upgrade.',
              ),
            if (data.announcementUrl != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(data.announcementUrl!),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Release notes'),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _beginUpdate(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmAction(
      context,
      title: 'Install update',
      message:
          'AdGuard Home will download and install the new version and restart. '
          'All clients lose DNS service briefly.',
      confirmLabel: 'Update now',
    );
    if (!confirmed) return;
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.global.beginUpdate();
      if (!context.mounted) return;
      showMessage(context, 'Update started. The server restarts shortly.');
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnack(context, error);
    }
  }
}
