import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/http_client.dart';
import '../../data/models/models.dart';

enum HealthSeverity { critical, warning, info }

class HealthAlert {
  const HealthAlert({
    required this.severity,
    required this.title,
    required this.message,
    this.route,
    this.actionLabel,
  });

  final HealthSeverity severity;
  final String title;
  final String message;
  final String? route;
  final String? actionLabel;
}

Future<T?> tryFetch<T>(Future<T> Function() action) async {
  try {
    return await action();
  } catch (error) {
    return null;
  }
}

final healthAlertsProvider = FutureProvider<List<HealthAlert>>((ref) async {
  final connection = await ref.watch(activeConnectionProvider.future);
  if (connection == null) {
    return const [
      HealthAlert(
        severity: HealthSeverity.critical,
        title: 'No server selected',
        message:
            'Add an AdGuard Home server profile before health checks can run.',
        route: '/profiles',
        actionLabel: 'Open server profiles',
      ),
    ];
  }

  final api = connection.api;
  final alerts = <HealthAlert>[];

  final ServerStatus status;
  try {
    status = await api.global.status();
  } catch (error) {
    return [
      HealthAlert(
        severity: HealthSeverity.critical,
        title: 'Server unreachable',
        message: mapError(error).message,
        route: '/profiles',
        actionLabel: 'Check the profile',
      ),
    ];
  }

  if (!status.running) {
    alerts.add(
      const HealthAlert(
        severity: HealthSeverity.critical,
        title: 'DNS server is stopped',
        message:
            'AdGuard Home is not answering DNS requests. Restart the container '
            'or service.',
      ),
    );
  }

  if (!status.protectionEnabled) {
    alerts.add(
      HealthAlert(
        severity: HealthSeverity.warning,
        title: status.protectionPaused
            ? 'Protection is paused'
            : 'Protection is disabled',
        message: status.protectionPaused
            ? 'Blocking is temporarily paused and will resume automatically.'
            : 'DNS requests are not being filtered at the moment.',
        route: '/',
        actionLabel: 'Open dashboard',
      ),
    );
  }

  final filtering = await tryFetch(api.filtering.status);
  if (filtering == null) {
    alerts.add(
      const HealthAlert(
        severity: HealthSeverity.info,
        title: 'Filtering status unavailable',
        message:
            'The server did not return filtering information. The filtering '
            'endpoints may be missing on this version.',
      ),
    );
  } else {
    if (!filtering.enabled) {
      alerts.add(
        const HealthAlert(
          severity: HealthSeverity.warning,
          title: 'Filtering is disabled',
          message: 'Filter lists and custom rules are not being applied.',
          route: '/filtering',
          actionLabel: 'Open filtering',
        ),
      );
    }
    final staleThreshold = Duration(hours: filtering.interval * 2);
    final stale = filtering.filters
        .where(
          (filter) =>
              filter.enabled &&
              filter.lastUpdated != null &&
              DateTime.now().difference(filter.lastUpdated!) > staleThreshold,
        )
        .map((filter) => filter.name.isEmpty ? filter.url : filter.name)
        .toList(growable: false);
    if (stale.isNotEmpty) {
      alerts.add(
        HealthAlert(
          severity: HealthSeverity.warning,
          title: 'Filter lists may be stale',
          message:
              'These lists have not been updated within twice the configured '
              'interval: ${stale.take(5).join(', ')}'
              '${stale.length > 5 ? ' and ${stale.length - 5} more' : ''}.',
          route: '/filtering',
          actionLabel: 'Refresh filters',
        ),
      );
    }
    final disabled = filtering.filters
        .where((filter) => !filter.enabled)
        .length;
    if (disabled > 0) {
      alerts.add(
        HealthAlert(
          severity: HealthSeverity.info,
          title: '$disabled filter list(s) disabled',
          message: 'Disabled lists do not contribute any blocking rules.',
          route: '/filtering',
          actionLabel: 'Review lists',
        ),
      );
    }
  }

  final queryLog = await tryFetch(api.queryLog.config);
  if (queryLog != null && !queryLog.enabled) {
    alerts.add(
      const HealthAlert(
        severity: HealthSeverity.info,
        title: 'Query log is disabled',
        message: 'No new DNS queries are being recorded.',
        route: '/querylog/settings',
        actionLabel: 'Open log settings',
      ),
    );
  }

  final statsConfig = await tryFetch(api.stats.config);
  if (statsConfig != null && !statsConfig.enabled) {
    alerts.add(
      const HealthAlert(
        severity: HealthSeverity.info,
        title: 'Statistics are disabled',
        message: 'The dashboard shows no historical data.',
        route: '/stats/settings',
        actionLabel: 'Open statistics settings',
      ),
    );
  }

  final tls = await tryFetch(api.tls.status);
  if (tls != null && tls.enabled) {
    if (tls.warningValidation.isNotEmpty) {
      alerts.add(
        HealthAlert(
          severity: HealthSeverity.warning,
          title: 'TLS configuration warning',
          message: tls.warningValidation,
          route: '/tls',
          actionLabel: 'Open encryption settings',
        ),
      );
    }
    final expiry = tls.notAfter;
    if (expiry != null) {
      if (expiry.isBefore(DateTime.now())) {
        alerts.add(
          const HealthAlert(
            severity: HealthSeverity.critical,
            title: 'TLS certificate expired',
            message:
                'Clients using DoH, DoT or the HTTPS admin interface will fail '
                'certificate validation.',
            route: '/tls',
            actionLabel: 'Renew certificate',
          ),
        );
      } else if (expiry.difference(DateTime.now()).inDays <= 30) {
        alerts.add(
          HealthAlert(
            severity: HealthSeverity.warning,
            title: 'TLS certificate expires soon',
            message:
                'The certificate expires on ${expiry.toIso8601String().split('T').first}.',
            route: '/tls',
            actionLabel: 'Review certificate',
          ),
        );
      }
    }
  }

  final version = await tryFetch(api.global.checkVersion);
  if (version != null && version.hasUpdate) {
    alerts.add(
      HealthAlert(
        severity: HealthSeverity.info,
        title: 'Update available: ${version.newVersion}',
        message: version.announcement?.isNotEmpty ?? false
            ? version.announcement!
            : 'A newer AdGuard Home version is available.',
        route: '/',
        actionLabel: 'Open dashboard',
      ),
    );
  }

  alerts.sort((a, b) => a.severity.index.compareTo(b.severity.index));
  return alerts;
});
