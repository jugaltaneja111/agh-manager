import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/form_fields.dart';

class ClientEditScreen extends ConsumerStatefulWidget {
  const ClientEditScreen({super.key, this.client});

  final Client? client;

  @override
  ConsumerState<ClientEditScreen> createState() => _ClientEditScreenState();
}

class _ClientEditScreenState extends ConsumerState<ClientEditScreen> {
  late final TextEditingController _name;
  late final TextEditingController _cacheSize;

  late List<String> _ids;
  late List<String> _blockedServices;
  late List<String> _upstreams;
  late List<String> _tags;

  late bool _useGlobalSettings;
  late bool _filteringEnabled;
  late bool _parentalEnabled;
  late bool _safebrowsingEnabled;
  late bool _useGlobalBlockedServices;
  late bool _ignoreQuerylog;
  late bool _ignoreStatistics;
  late bool _upstreamsCacheEnabled;
  late SafeSearchConfig _safeSearch;

  bool _saving = false;
  String? _error;

  bool get _isNew => widget.client == null;

  @override
  void initState() {
    super.initState();
    final client = widget.client;
    _name = TextEditingController(text: client?.name ?? '');
    _cacheSize = TextEditingController(
      text: client?.upstreamsCacheSize?.toString() ?? '',
    );
    _ids = List<String>.of(client?.ids ?? const []);
    _blockedServices = List<String>.of(client?.blockedServices ?? const []);
    _upstreams = List<String>.of(client?.upstreams ?? const []);
    _tags = List<String>.of(client?.tags ?? const []);
    _useGlobalSettings = client?.useGlobalSettings ?? true;
    _filteringEnabled = client?.filteringEnabled ?? true;
    _parentalEnabled = client?.parentalEnabled ?? true;
    _safebrowsingEnabled = client?.safebrowsingEnabled ?? true;
    _useGlobalBlockedServices = client?.useGlobalBlockedServices ?? true;
    _ignoreQuerylog = client?.ignoreQuerylog ?? false;
    _ignoreStatistics = client?.ignoreStatistics ?? false;
    _upstreamsCacheEnabled = client?.upstreamsCacheEnabled ?? false;
    _safeSearch = client?.safeSearch ?? const SafeSearchConfig();
  }

  @override
  void dispose() {
    _name.dispose();
    _cacheSize.dispose();
    super.dispose();
  }

  Future<void> _editIds() async {
    final result = await editStringList(
      context,
      title: 'Client identifiers',
      initial: _ids,
      label: 'One identifier per line',
      helperText: 'IP address, CIDR range (192.168.1.0/24), MAC address or ClientID.',
      splitOnCommas: true,
    );
    if (!mounted || result == null) return;
    setState(() => _ids = result);
  }

  Future<void> _editBlockedServices() async {
    final all = ref.read(blockedServicesAllProvider).valueOrNull;
    final available =
        all?.blockedServices.map((service) => service.id).toList() ??
            const <String>[];
    final result = await editStringList(
      context,
      title: 'Blocked services',
      initial: _blockedServices,
      label: 'Service IDs, one per line',
      helperText: available.isEmpty
          ? 'Enter the blocked service IDs.'
          : 'Available IDs: ${available.join(', ')}',
      splitOnCommas: true,
    );
    if (!mounted || result == null) return;
    setState(() => _blockedServices = result);
  }

  Future<void> _editUpstreams() async {
    final result = await editStringList(
      context,
      title: 'Upstreams',
      initial: _upstreams,
      label: 'One upstream per line',
      helperText: 'DNS upstream addresses used for this client.',
      splitOnCommas: true,
    );
    if (!mounted || result == null) return;
    setState(() => _upstreams = result);
  }

  Future<void> _editTags() async {
    final supported =
        ref.read(clientsProvider).valueOrNull?.supportedTags ?? const <String>[];
    final result = await editStringList(
      context,
      title: 'Tags',
      initial: _tags,
      label: 'One tag per line',
      helperText: supported.isEmpty
          ? 'Enter tags to assign to this client.'
          : 'Supported tags: ${supported.join(', ')}',
      splitOnCommas: true,
    );
    if (!mounted || result == null) return;
    setState(() => _tags = result);
  }

  String _rangeText(DayRange? range) {
    if (range == null || range.isEmpty) return 'Not blocked';
    return '${formatClockFromDayMillis(range.start)}–${formatClockFromDayMillis(range.end)}';
  }

  Client _buildClient() {
    return Client(
      name: _name.text.trim(),
      ids: _ids,
      useGlobalSettings: _useGlobalSettings,
      filteringEnabled: _filteringEnabled,
      parentalEnabled: _parentalEnabled,
      safebrowsingEnabled: _safebrowsingEnabled,
      safeSearch: _safeSearch,
      useGlobalBlockedServices: _useGlobalBlockedServices,
      blockedServicesSchedule: widget.client?.blockedServicesSchedule,
      blockedServices: _blockedServices,
      upstreams: _upstreams,
      tags: _tags,
      ignoreQuerylog: _ignoreQuerylog,
      ignoreStatistics: _ignoreStatistics,
      upstreamsCacheEnabled: _upstreamsCacheEnabled,
      upstreamsCacheSize: int.tryParse(_cacheSize.text.trim()),
    );
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Give this client a name.');
      return;
    }
    if (_isNew && _ids.isEmpty) {
      setState(
        () => _error =
            'Add at least one identifier (IP address, CIDR range, MAC address or ClientID).',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      if (_isNew) {
        await connection.api.clients.add(_buildClient());
      } else {
        await connection.api.clients.update(
          ClientUpdateRequest(name: widget.client!.name, data: _buildClient()),
        );
      }
      ref.invalidate(clientsProvider);
      if (!mounted) return;
      showMessage(context, _isNew ? 'Client added.' : 'Client updated.');
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showErrorSnack(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final schedule = widget.client?.blockedServicesSchedule;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Add client' : 'Edit client'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          SectionCard(
            title: 'Client',
            subtitle: 'Name and identifiers used to match this device.',
            children: [
              LabeledTextField(label: 'Name', controller: _name),
              ChipListEditor(
                label: 'Identifiers',
                values: _ids,
                onEdit: _editIds,
                emptyText: 'No identifiers',
                helperText:
                    'IP address, CIDR range, MAC address or ClientID.',
              ),
              LabeledSwitch(
                title: 'Use global settings',
                subtitle: 'Ignore the per-client configuration below.',
                value: _useGlobalSettings,
                onChanged: (value) =>
                    setState(() => _useGlobalSettings = value),
              ),
            ],
          ),
          if (!_useGlobalSettings) ...[
            SectionCard(
              title: 'Protection',
              children: [
                LabeledSwitch(
                  title: 'Filtering',
                  value: _filteringEnabled,
                  onChanged: (value) =>
                      setState(() => _filteringEnabled = value),
                ),
                LabeledSwitch(
                  title: 'Parental control',
                  value: _parentalEnabled,
                  onChanged: (value) =>
                      setState(() => _parentalEnabled = value),
                ),
                LabeledSwitch(
                  title: 'Safe browsing',
                  value: _safebrowsingEnabled,
                  onChanged: (value) =>
                      setState(() => _safebrowsingEnabled = value),
                ),
                LabeledSwitch(
                  title: 'Enforce safe search',
                  subtitle: 'Enable safe search enforcement for this client.',
                  value: _safeSearch.enabled,
                  onChanged: (value) => setState(
                    () => _safeSearch = _safeSearch.copyWith(enabled: value),
                  ),
                ),
              ],
            ),
            SectionCard(
              title: 'Safe search engines',
              children: [
                for (final engine in SafeSearchConfig.engines)
                  LabeledSwitch(
                    title: SafeSearchConfig.engineLabel(engine),
                    value: _safeSearch.engineEnabled(engine),
                    enabled: _safeSearch.enabled,
                    onChanged: (value) => setState(
                      () => _safeSearch = _safeSearch.withEngine(engine, value),
                    ),
                  ),
              ],
            ),
            SectionCard(
              title: 'Blocked services',
              children: [
                LabeledSwitch(
                  title: 'Use global blocked services',
                  value: _useGlobalBlockedServices,
                  onChanged: (value) =>
                      setState(() => _useGlobalBlockedServices = value),
                ),
                if (!_useGlobalBlockedServices)
                  ChipListEditor(
                    label: 'Blocked services',
                    values: _blockedServices,
                    onEdit: _editBlockedServices,
                    helperText: 'Service IDs blocked for this client.',
                  ),
                if (schedule != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Blocked services schedule (read-only)',
                    style: theme.textTheme.bodyMedium,
                  ),
                  for (final key in Schedule.dayKeys)
                    InfoRow(
                      label: Schedule.dayLabel(key),
                      value: _rangeText(schedule.rangeFor(key)),
                    ),
                ],
              ],
            ),
            SectionCard(
              title: 'Advanced',
              children: [
                ChipListEditor(
                  label: 'Upstreams',
                  values: _upstreams,
                  onEdit: _editUpstreams,
                  helperText: 'DNS upstream addresses for this client.',
                ),
                ChipListEditor(
                  label: 'Tags',
                  values: _tags,
                  onEdit: _editTags,
                  helperText: 'Tags assigned to this client.',
                ),
                LabeledSwitch(
                  title: 'Ignore query log',
                  value: _ignoreQuerylog,
                  onChanged: (value) =>
                      setState(() => _ignoreQuerylog = value),
                ),
                LabeledSwitch(
                  title: 'Ignore statistics',
                  value: _ignoreStatistics,
                  onChanged: (value) =>
                      setState(() => _ignoreStatistics = value),
                ),
                LabeledSwitch(
                  title: 'Upstream cache',
                  value: _upstreamsCacheEnabled,
                  onChanged: (value) =>
                      setState(() => _upstreamsCacheEnabled = value),
                ),
                if (_upstreamsCacheEnabled)
                  LabeledTextField(
                    label: 'Upstream cache size (bytes)',
                    controller: _cacheSize,
                    keyboardType: TextInputType.number,
                  ),
              ],
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: InlineError(message: _error!),
            ),
        ],
      ),
    );
  }
}
