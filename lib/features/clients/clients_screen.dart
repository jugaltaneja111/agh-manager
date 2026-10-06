import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class ClientsScreen extends ConsumerStatefulWidget {
  const ClientsScreen({super.key});

  @override
  ConsumerState<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends ConsumerState<ClientsScreen> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _searchOnServer() async {
    final value = await promptText(
      context,
      title: 'Search on server',
      label: 'IP, CIDR, MAC or ClientID',
      helperText: 'The server resolves the client entry for this identifier.',
      confirmLabel: 'Search',
    );
    if (!mounted || value == null || value.trim().isEmpty) return;
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      final results = await connection.api.clients.search([value.trim()]);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Search results'),
          content: SizedBox(
            width: 420,
            child: results.isEmpty
                ? const Text('No client entry matched this identifier.')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final entry in results)
                        ListTile(
                          dense: true,
                          title: Text(entry.id),
                          subtitle: Text(_searchSubtitle(entry)),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    }
  }

  String _searchSubtitle(ClientSearchEntry entry) {
    final client = entry.client;
    final name = client.name.isEmpty ? 'No name' : client.name;
    if (client.disallowed == true) {
      final rule = client.disallowedRule;
      return rule == null || rule.isEmpty
          ? '$name · blocked'
          : '$name · blocked ($rule)';
    }
    return name;
  }

  String _summary(Client client) {
    if (client.useGlobalSettings) return 'Global settings';
    final parts = <String>[];
    if (client.filteringEnabled) parts.add('Filtering');
    if (client.parentalEnabled) parts.add('Parental control');
    if (client.safebrowsingEnabled) parts.add('Safe browsing');
    if (client.safesearchEnabled) parts.add('Safe search');
    if (client.blockedServices.isNotEmpty) parts.add('Blocked services');
    return parts.isEmpty ? 'All modules off' : parts.join(', ');
  }

  Future<void> _delete(Client client) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete client',
      message: 'Remove "${client.name}" from this server?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.clients.delete(client.name);
      ref.invalidate(clientsProvider);
      if (!mounted) return;
      showMessage(context, 'Client deleted.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clients'),
        actions: [
          IconButton(
            tooltip: 'Search on server',
            onPressed: _searchOnServer,
            icon: const Icon(Icons.person_search),
          ),
          IconButton(
            tooltip: 'Access control',
            onPressed: () => context.push('/clients/access'),
            icon: const Icon(Icons.security),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/clients/edit'),
        child: const Icon(Icons.add),
      ),
      body: AsyncView<ClientsResponse>(
        value: ref.watch(clientsProvider),
        onRetry: () => ref.invalidate(clientsProvider),
        builder: (context, data) => _buildBody(context, data),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ClientsResponse data) {
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final clients = data.clients.where((client) {
      if (query.isEmpty) return true;
      if (client.name.toLowerCase().contains(query)) return true;
      return client.ids.any((id) => id.toLowerCase().contains(query));
    }).toList(growable: false);

    return ListView(
      padding:
          EdgeInsets.only(bottom: 88 + MediaQuery.paddingOf(context).bottom),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: LabeledTextField(
            label: 'Search clients',
            controller: _search,
            prefixIcon: const Icon(Icons.search),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            'Configured clients',
            style: theme.textTheme.titleMedium,
          ),
        ),
        if (data.clients.isEmpty)
          EmptyState(
            icon: Icons.people_outline,
            title: 'No clients yet',
            message:
                'Add a client to give a device its own filtering, safe search '
                'and blocked service settings.',
            action: FilledButton.icon(
              onPressed: () => context.push('/clients/edit'),
              icon: const Icon(Icons.add),
              label: const Text('Add client'),
            ),
          )
        else if (clients.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              'No clients match your search.',
              style: theme.textTheme.bodyMedium,
            ),
          )
        else ...[
          for (final client in clients) _clientTile(context, client),
        ],
        if (data.autoClients.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              'Auto clients',
              style: theme.textTheme.titleMedium,
            ),
          ),
          for (final auto in data.autoClients)
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: SimpleListTile(
                leading: const Icon(Icons.devices_other),
                title: auto.label,
                subtitle: _autoSubtitle(auto),
              ),
            ),
        ],
      ],
    );
  }

  String _autoSubtitle(ClientAuto auto) {
    final parts = <String>[];
    if (auto.ip.isNotEmpty && auto.ip != auto.label) parts.add(auto.ip);
    if (auto.source.isNotEmpty) parts.add(auto.source);
    return parts.join(' · ');
  }

  Widget _clientTile(BuildContext context, Client client) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ListTile(
        title: Row(
          children: [
            Expanded(child: Text(client.name)),
            if (client.isBlocked)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: StatusPill(label: 'blocked', ok: false),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (client.ids.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(client.ids.join(', ')),
              ),
            Text(_summary(client), style: theme.textTheme.bodySmall),
            if (client.tags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in client.tags)
                      Chip(
                        label: Text(tag),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') {
              context.push('/clients/edit', extra: client);
              return;
            }
            _delete(client);
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'edit', child: Text('Edit')),
            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
        onTap: () => context.push('/clients/edit', extra: client),
      ),
    );
  }
}
