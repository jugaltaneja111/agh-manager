import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/server_providers.dart';
import '../../widgets/async_view.dart';
import 'health_alerts.dart';

class HealthScreen extends ConsumerWidget {
  const HealthScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(healthAlertsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Health center'),
        actions: [
          IconButton(
            tooltip: 'Run checks again',
            onPressed: () {
              ref.invalidate(healthAlertsProvider);
              refreshAllServerData(ref);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: AsyncView<List<HealthAlert>>(
        value: alerts,
        onRetry: () => ref.invalidate(healthAlertsProvider),
        isEmpty: (data) => data.isEmpty,
        empty: const EmptyState(
          icon: Icons.verified_outlined,
          title: 'Everything looks good',
          message:
              'No problems were detected on this AdGuard Home server. Checks '
              'run whenever you open this screen.',
        ),
        builder: (context, data) => ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: data.length,
          itemBuilder: (context, index) => _AlertCard(alert: data[index]),
        ),
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert});

  final HealthAlert alert;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (IconData icon, Color color) = switch (alert.severity) {
      HealthSeverity.critical => (Icons.error, scheme.error),
      HealthSeverity.warning => (Icons.warning_amber, scheme.tertiary),
      HealthSeverity.info => (Icons.info_outline, scheme.primary),
    };

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    alert.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(alert.message),
            if (alert.route != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonal(
                  onPressed: () => context.push(alert.route!),
                  child: Text(alert.actionLabel ?? 'Open'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
