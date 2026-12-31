import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class FilteringScreen extends ConsumerWidget {
  const FilteringScreen({super.key});

  static const List<int> intervalOptions = [1, 3, 6, 12, 24, 48, 72, 168];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(filteringStatusProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Filtering'),
        actions: [
          IconButton(
            tooltip: 'Check host',
            onPressed: () => context.push('/filtering/check'),
            icon: const Icon(Icons.travel_explore),
          ),
          IconButton(
            tooltip: 'Custom rules',
            onPressed: () => context.push('/filtering/rules'),
            icon: const Icon(Icons.edit_note),
          ),
          IconButton(
            tooltip: 'Refresh filters',
            onPressed: () => refreshFilters(context, ref, whitelist: false),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: AsyncView<FilterStatus>(
        value: status,
        onRetry: () => ref.invalidate(filteringStatusProvider),
        builder: (context, data) => ListView(
          padding: EdgeInsets.only(
            bottom: 32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            SectionCard(
              title: 'Filtering',
              subtitle: data.enabled
                  ? 'Rules are being applied'
                  : 'All filtering is disabled',
              trailing: Switch(
                value: data.enabled,
                onChanged: (value) => _setEnabled(context, ref, data, value),
              ),
              children: [
                LabeledDropdown<int>(
                  label: 'Update interval (hours)',
                  value: intervalOptions.contains(data.interval)
                      ? data.interval
                      : intervalOptions[4],
                  items: [
                    for (final option in intervalOptions)
                      DropdownMenuItem(
                        value: option,
                        child: Text(option == 1 ? '1 hour' : '$option hours'),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    _setConfig(
                      context,
                      ref,
                      enabled: data.enabled,
                      interval: value,
                    );
                  },
                ),
                InfoRow(label: 'Blocklists', value: '${data.filters.length}'),
                InfoRow(
                  label: 'Allowlists',
                  value: '${data.whitelistFilters.length}',
                ),
                InfoRow(
                  label: 'Rules in use',
                  value: formatInt(data.totalRulesCount),
                ),
                InfoRow(
                  label: 'Custom rules',
                  value: '${data.userRules.length}',
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/filtering/rules'),
                        icon: const Icon(Icons.edit_note),
                        label: const Text('Custom rules'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/filtering/check'),
                        icon: const Icon(Icons.travel_explore),
                        label: const Text('Check host'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            _FilterListSection(
              title: 'Blocklists',
              subtitle: 'Subscriptions whose rules block requests',
              filters: data.filters,
              whitelist: false,
            ),
            _FilterListSection(
              title: 'Allowlists',
              subtitle: 'Subscriptions whose rules unblock requests',
              filters: data.whitelistFilters,
              whitelist: true,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setEnabled(
    BuildContext context,
    WidgetRef ref,
    FilterStatus status,
    bool enabled,
  ) async {
    await _setConfig(context, ref, enabled: enabled, interval: status.interval);
  }

  Future<void> _setConfig(
    BuildContext context,
    WidgetRef ref, {
    required bool enabled,
    required int interval,
  }) async {
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.filtering.setConfig(
        FilterConfig(enabled: enabled, interval: interval),
      );
      ref.invalidate(filteringStatusProvider);
      ref.invalidate(statusProvider);
      if (!context.mounted) return;
      showMessage(context, 'Filtering settings saved.');
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnack(context, error);
    }
  }
}

Future<void> refreshFilters(
  BuildContext context,
  WidgetRef ref, {
  required bool whitelist,
}) async {
  try {
    final connection = await ref.read(activeConnectionProvider.future);
    if (connection == null) throw AppError.noServerSelected();
    final result = await connection.api.filtering.refresh(whitelist: whitelist);
    ref.invalidate(filteringStatusProvider);
    if (!context.mounted) return;
    if (result.updated == 0) {
      showMessage(
        context,
        'No lists needed an update. Refreshing is rate limited by design.',
      );
    } else {
      showMessage(context, 'Updated ${result.updated} filter list(s).');
    }
  } catch (error) {
    if (!context.mounted) return;
    if (error is AppError && error.kind == AppErrorKind.rateLimited) {
      showMessage(
        context,
        'The server is rate limiting filter refreshes. Try again later.',
      );
      return;
    }
    showErrorSnack(context, error);
  }
}

class _FilterListSection extends ConsumerWidget {
  const _FilterListSection({
    required this.title,
    required this.subtitle,
    required this.filters,
    required this.whitelist,
  });

  final String title;
  final String subtitle;
  final List<FilterSubscription> filters;
  final bool whitelist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      title: title,
      subtitle: subtitle,
      trailing: IconButton(
        tooltip: 'Add list',
        onPressed: () => _showEditor(context, ref, null),
        icon: const Icon(Icons.add),
      ),
      children: [
        if (filters.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No lists configured.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        else
          for (final filter in filters)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(filter.name.isEmpty ? filter.url : filter.name),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    filter.url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${formatInt(filter.rulesCount)} rules · updated '
                    '${formatRelative(filter.lastUpdated)}'
                    '${filter.enabled ? '' : ' · disabled'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                onSelected: (value) async {
                  switch (value) {
                    case 'toggle':
                      await _toggle(context, ref, filter);
                    case 'edit':
                      await _showEditor(context, ref, filter);
                    case 'delete':
                      await _delete(context, ref, filter);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'toggle',
                    child: Text(filter.enabled ? 'Disable' : 'Enable'),
                  ),
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  const PopupMenuItem(value: 'delete', child: Text('Remove')),
                ],
              ),
            ),
      ],
    );
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    FilterSubscription filter,
  ) async {
    await _set(
      context,
      ref,
      FilterSetUrlRequest(
        url: filter.url,
        whitelist: whitelist,
        data: FilterSetUrlData(
          enabled: !filter.enabled,
          name: filter.name,
          url: filter.url,
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    FilterSubscription filter,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Remove list',
      message: 'Remove "${filter.name.isEmpty ? filter.url : filter.name}"?',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.filtering.removeUrl(
        RemoveFilterRequest(url: filter.url, whitelist: whitelist),
      );
      ref.invalidate(filteringStatusProvider);
      if (!context.mounted) return;
      showMessage(context, 'List removed.');
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnack(context, error);
    }
  }

  Future<void> _set(
    BuildContext context,
    WidgetRef ref,
    FilterSetUrlRequest request,
  ) async {
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.filtering.setUrl(request);
      ref.invalidate(filteringStatusProvider);
      if (!context.mounted) return;
      showMessage(context, 'List updated.');
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnack(context, error);
    }
  }

  Future<void> _showEditor(
    BuildContext context,
    WidgetRef ref,
    FilterSubscription? filter,
  ) async {
    final name = TextEditingController(text: filter?.name ?? '');
    final url = TextEditingController(text: filter?.url ?? '');
    var enabled = filter?.enabled ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(filter == null ? 'Add list' : 'Edit list'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: url,
                decoration: const InputDecoration(
                  labelText: 'URL or absolute file path',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enabled'),
                value: enabled,
                onChanged: (value) => setState(() => enabled = value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(url.text.trim().isNotEmpty),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved != true) {
      name.dispose();
      url.dispose();
      return;
    }

    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      if (filter == null) {
        await connection.api.filtering.addUrl(
          AddFilterRequest(
            name: name.text.trim(),
            url: url.text.trim(),
            whitelist: whitelist,
          ),
        );
      } else {
        await connection.api.filtering.setUrl(
          FilterSetUrlRequest(
            url: filter.url,
            whitelist: whitelist,
            data: FilterSetUrlData(
              enabled: enabled,
              name: name.text.trim(),
              url: url.text.trim(),
            ),
          ),
        );
      }
      ref.invalidate(filteringStatusProvider);
      if (!context.mounted) return;
      showMessage(context, filter == null ? 'List added.' : 'List updated.');
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnack(context, error);
    } finally {
      name.dispose();
      url.dispose();
    }
  }
}
