import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class AccessScreen extends ConsumerStatefulWidget {
  const AccessScreen({super.key});

  @override
  ConsumerState<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends ConsumerState<AccessScreen> {
  List<String> _allowed = const [];
  List<String> _disallowed = const [];
  List<String> _blockedHosts = const [];
  bool _seeded = false;
  bool _saving = false;

  void _seed(AccessList data) {
    if (_seeded) return;
    _allowed = List<String>.of(data.allowedClients);
    _disallowed = List<String>.of(data.disallowedClients);
    _blockedHosts = List<String>.of(data.blockedHosts);
    _seeded = true;
  }

  List<String> get _overlap {
    final disallowed = _disallowed.toSet();
    return _allowed
        .where(disallowed.contains)
        .toList(growable: false);
  }

  Future<void> _editAllowed() async {
    final result = await editStringList(
      context,
      title: 'Allowed clients',
      initial: _allowed,
      label: 'One client per line',
      helperText:
          'IP address, CIDR range, MAC address or ClientID. Leave empty to allow everything.',
      splitOnCommas: true,
    );
    if (!mounted || result == null) return;
    setState(() => _allowed = result);
  }

  Future<void> _editDisallowed() async {
    final result = await editStringList(
      context,
      title: 'Disallowed clients',
      initial: _disallowed,
      label: 'One client per line',
      helperText: 'IP address, CIDR range, MAC address or ClientID.',
      splitOnCommas: true,
    );
    if (!mounted || result == null) return;
    setState(() => _disallowed = result);
  }

  Future<void> _editBlockedHosts() async {
    final result = await editStringList(
      context,
      title: 'Blocked hosts',
      initial: _blockedHosts,
      label: 'One host per line',
      helperText: 'Host names that are blocked for every client.',
      splitOnCommas: true,
    );
    if (!mounted || result == null) return;
    setState(() => _blockedHosts = result);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.clients.setAccess(
        AccessList(
          allowedClients: _allowed,
          disallowedClients: _disallowed,
          blockedHosts: _blockedHosts,
        ),
      );
      ref.invalidate(accessListProvider);
      if (!mounted) return;
      showMessage(context, 'Access list saved.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Access control'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: AsyncView<AccessList>(
        value: ref.watch(accessListProvider),
        onRetry: () => ref.invalidate(accessListProvider),
        builder: (context, data) {
          _seed(data);
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              SectionCard(
                title: 'Allowed clients',
                subtitle:
                    'An empty allowed list means everything is allowed.',
                children: [
                  ChipListEditor(
                    label: 'Allowed clients',
                    values: _allowed,
                    onEdit: _editAllowed,
                    helperText:
                        'Empty means all clients are allowed to use this server.',
                  ),
                ],
              ),
              SectionCard(
                title: 'Disallowed clients',
                children: [
                  ChipListEditor(
                    label: 'Disallowed clients',
                    values: _disallowed,
                    onEdit: _editDisallowed,
                    helperText: 'Clients that are never allowed to use this server.',
                  ),
                ],
              ),
              SectionCard(
                title: 'Blocked hosts',
                children: [
                  ChipListEditor(
                    label: 'Blocked hosts',
                    values: _blockedHosts,
                    onEdit: _editBlockedHosts,
                    helperText: 'Host names blocked for every client.',
                  ),
                ],
              ),
              if (_overlap.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: InlineError(
                    message:
                        'These entries appear in both the allowed and disallowed lists: ${_overlap.join(', ')}',
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
