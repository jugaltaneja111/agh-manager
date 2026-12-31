import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../data/api/adguard_api.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class DhcpScreen extends ConsumerStatefulWidget {
  const DhcpScreen({super.key});

  @override
  ConsumerState<DhcpScreen> createState() => _DhcpScreenState();
}

class _DhcpScreenState extends ConsumerState<DhcpScreen> {
  final TextEditingController _interface = TextEditingController();
  final TextEditingController _gateway = TextEditingController();
  final TextEditingController _subnet = TextEditingController();
  final TextEditingController _v4Start = TextEditingController();
  final TextEditingController _v4End = TextEditingController();
  final TextEditingController _v4Lease = TextEditingController();
  final TextEditingController _v6Start = TextEditingController();
  final TextEditingController _v6Lease = TextEditingController();
  final TextEditingController _searchInterface = TextEditingController();

  bool _enabled = false;
  bool _initialized = false;
  bool _busy = false;
  bool _searching = false;
  String? _error;
  DhcpSearchResult? _searchResult;

  @override
  void dispose() {
    _interface.dispose();
    _gateway.dispose();
    _subnet.dispose();
    _v4Start.dispose();
    _v4End.dispose();
    _v4Lease.dispose();
    _v6Start.dispose();
    _v6Lease.dispose();
    _searchInterface.dispose();
    super.dispose();
  }

  void _initFrom(DhcpStatus status) {
    final config = status.config;
    _enabled = config.enabled;
    _interface.text = config.interfaceName;
    _searchInterface.text = config.interfaceName;
    _gateway.text = config.v4.gatewayIp;
    _subnet.text = config.v4.subnetMask;
    _v4Start.text = config.v4.rangeStart;
    _v4End.text = config.v4.rangeEnd;
    _v4Lease.text = config.v4.leaseDuration.toString();
    _v6Start.text = config.v6.rangeStart;
    _v6Lease.text = config.v6.leaseDuration.toString();
    _initialized = true;
  }

  int _parseInt(TextEditingController controller, int fallback) {
    return int.tryParse(controller.text.trim()) ?? fallback;
  }

  DhcpConfig _buildConfig() {
    return DhcpConfig(
      enabled: _enabled,
      interfaceName: _interface.text.trim(),
      v4: DhcpConfigV4(
        gatewayIp: _gateway.text.trim(),
        subnetMask: _subnet.text.trim(),
        rangeStart: _v4Start.text.trim(),
        rangeEnd: _v4End.text.trim(),
        leaseDuration: _parseInt(_v4Lease, 86400),
      ),
      v6: DhcpConfigV6(
        rangeStart: _v6Start.text.trim(),
        leaseDuration: _parseInt(_v6Lease, 86400),
      ),
    );
  }

  String? _validate(DhcpConfig config) {
    if (!config.enabled) return null;
    if (config.interfaceName.isEmpty) {
      return 'Select a network interface before enabling the DHCP server.';
    }
    if (config.v4.rangeStart.isEmpty || config.v4.rangeEnd.isEmpty) {
      return 'The IPv4 range start and end are required when DHCP is enabled.';
    }
    return null;
  }

  Future<void> _mutate(
    Future<void> Function(AdGuardApi api) action,
    String successMessage,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await action(connection.api);
      ref.invalidate(dhcpStatusProvider);
      if (!mounted) return;
      showMessage(context, successMessage);
    } on AppError catch (error) {
      if (!mounted) return;
      if (error.isUnsupported) {
        showErrorSnack(context, error);
      } else {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final config = _buildConfig();
    final validation = _validate(config);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() => _error = null);
    await _mutate(
      (api) => api.dhcp.setConfig(config),
      'DHCP configuration saved.',
    );
  }

  Future<DhcpStaticLease?> _showLeaseDialog(
    BuildContext context, {
    DhcpStaticLease? initial,
  }) async {
    final macController = TextEditingController(text: initial?.mac ?? '');
    final ipController = TextEditingController(text: initial?.ip ?? '');
    final hostnameController = TextEditingController(
      text: initial?.hostname ?? '',
    );
    final result = await showDialog<DhcpStaticLease>(
      context: context,
      builder: (dialogContext) {
        String? errorText;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(
              initial == null ? 'Add static lease' : 'Edit static lease',
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: macController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'MAC address',
                    helperText: 'For example aa:bb:cc:dd:ee:ff',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ipController,
                  decoration: const InputDecoration(labelText: 'IP address'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: hostnameController,
                  decoration: const InputDecoration(
                    labelText: 'Hostname (optional)',
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      errorText!,
                      style: TextStyle(
                        color: Theme.of(dialogContext).colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final mac = macController.text.trim();
                  final ip = ipController.text.trim();
                  if (mac.isEmpty || ip.isEmpty) {
                    setDialogState(
                      () => errorText =
                          'MAC address and IP address are required.',
                    );
                    return;
                  }
                  Navigator.of(dialogContext).pop(
                    DhcpStaticLease(
                      mac: mac,
                      ip: ip,
                      hostname: hostnameController.text.trim(),
                    ),
                  );
                },
                child: Text(initial == null ? 'Add' : 'Save'),
              ),
            ],
          ),
        );
      },
    );
    macController.dispose();
    ipController.dispose();
    hostnameController.dispose();
    return result;
  }

  Future<void> _addLease() async {
    final lease = await _showLeaseDialog(context);
    if (lease == null || !mounted) return;
    await _mutate(
      (api) => api.dhcp.addStaticLease(lease),
      'Static lease added.',
    );
  }

  Future<void> _editLease(DhcpStaticLease lease) async {
    final updated = await _showLeaseDialog(context, initial: lease);
    if (updated == null || !mounted) return;
    await _mutate(
      (api) => api.dhcp.updateStaticLease(updated),
      'Static lease updated.',
    );
  }

  Future<void> _deleteLease(DhcpStaticLease lease) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete static lease',
      message: 'Remove the static lease ${lease.mac} → ${lease.ip}?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _mutate(
      (api) => api.dhcp.removeStaticLease(lease),
      'Static lease deleted.',
    );
  }

  Future<void> _resetConfig() async {
    final confirmed = await confirmAction(
      context,
      title: 'Reset DHCP configuration',
      message:
          'This clears the DHCP server configuration on AdGuard Home. '
          'Clients may lose their addresses.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.dhcp.reset();
      ref.invalidate(dhcpStatusProvider);
      final fresh = await ref.read(dhcpStatusProvider.future);
      if (!mounted) return;
      setState(() {
        _initFrom(fresh);
        _busy = false;
      });
      showMessage(context, 'DHCP configuration reset.');
    } on AppError catch (error) {
      if (!mounted) return;
      if (error.isUnsupported) {
        showErrorSnack(context, error);
      } else {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetLeases() async {
    final confirmed = await confirmAction(
      context,
      title: 'Reset leases',
      message:
          'This removes all current DHCP leases. Clients will request new '
          'addresses.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _mutate((api) => api.dhcp.resetLeases(), 'DHCP leases reset.');
  }

  Future<void> _findActive() async {
    final name = _searchInterface.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Choose an interface to search on.');
      return;
    }
    setState(() {
      _searching = true;
      _searchResult = null;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      final result = await connection.api.dhcp.findActiveDhcp(name);
      if (!mounted) return;
      setState(() => _searchResult = result);
    } on AppError catch (error) {
      if (!mounted) return;
      if (error.isUnsupported) {
        showErrorSnack(context, error);
      } else {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Widget _interfaceField({
    required TextEditingController controller,
    required AsyncValue<List<DhcpInterface>> interfaces,
    String label = 'Interface',
  }) {
    final items = interfaces.value ?? const <DhcpInterface>[];
    final names = items.map((item) => item.name).toList(growable: false);
    final current = controller.text.trim();
    final useDropdown =
        items.isNotEmpty && (current.isEmpty || names.contains(current));
    if (!useDropdown) {
      return LabeledTextField(
        label: label,
        controller: controller,
        helperText: current.isEmpty
            ? 'The network interface AdGuard Home should serve DHCP on.'
            : 'This interface is not in the server list; the typed value is kept.',
      );
    }
    return LabeledDropdown<String>(
      label: label,
      value: current.isEmpty ? null : current,
      items: [
        for (final item in items)
          DropdownMenuItem(
            value: item.name,
            child: Text(
              item.gatewayIp.isEmpty
                  ? item.name
                  : '${item.name} · ${item.gatewayIp}',
            ),
          ),
      ],
      onChanged: (value) => setState(() => controller.text = value ?? ''),
    );
  }

  List<Widget> _searchRows(DhcpSearchResult result) {
    final rows = <Widget>[];
    final v4 = result.v4;
    final v6 = result.v6;
    final v4Other = v4?.otherServer;
    final v4Static = v4?.staticIp;
    final v6Other = v6?.otherServer;
    if (v4Other != null) {
      rows.add(InfoRow(label: 'IPv4 other server', value: v4Other.found));
      if (v4Other.error.isNotEmpty) {
        rows.add(InfoRow(label: 'IPv4 error', value: v4Other.error));
      }
    }
    if (v4Static != null) {
      rows.add(InfoRow(label: 'IPv4 static IP', value: v4Static.static));
      if (v4Static.ip.isNotEmpty) {
        rows.add(InfoRow(label: 'Static IP address', value: v4Static.ip));
      }
    }
    if (v6Other != null) {
      rows.add(InfoRow(label: 'IPv6 other server', value: v6Other.found));
    }
    if (rows.isEmpty) {
      rows.add(const Text('No result returned for this interface.'));
    }
    return rows;
  }

  Widget _buildForm(
    DhcpStatus data,
    AsyncValue<List<DhcpInterface>> interfaces,
  ) {
    final searchResult = _searchResult;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        SectionCard(
          title: 'DHCP server',
          subtitle: 'Address pool and lease duration served by AdGuard Home.',
          children: [
            LabeledSwitch(
              title: 'Enable DHCP server',
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
            ),
            _interfaceField(controller: _interface, interfaces: interfaces),
            LabeledTextField(
              label: 'Gateway IP',
              controller: _gateway,
              helperText: 'IPv4 gateway handed to DHCP clients.',
            ),
            LabeledTextField(label: 'Subnet mask', controller: _subnet),
            LabeledTextField(label: 'Range start', controller: _v4Start),
            LabeledTextField(label: 'Range end', controller: _v4End),
            LabeledTextField(
              label: 'Lease duration (seconds)',
              controller: _v4Lease,
              keyboardType: TextInputType.number,
            ),
            const Divider(height: 24),
            LabeledTextField(
              label: 'IPv6 range start',
              controller: _v6Start,
              helperText: 'Leave empty to disable IPv6 leases.',
            ),
            LabeledTextField(
              label: 'IPv6 lease duration (seconds)',
              controller: _v6Lease,
              keyboardType: TextInputType.number,
            ),
            if (_error != null) InlineError(message: _error!),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save'),
              ),
            ),
          ],
        ),
        SectionCard(
          title: 'Static leases',
          subtitle: 'Reserved addresses assigned to specific MAC addresses.',
          trailing: TextButton.icon(
            onPressed: _busy ? null : _addLease,
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
          children: [
            if (data.staticLeases.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No static leases configured.'),
              )
            else
              for (final lease in data.staticLeases)
                SimpleListTile(
                  title: lease.hostname.isEmpty ? lease.mac : lease.hostname,
                  subtitle: '${lease.mac} · ${lease.ip}',
                  leading: const Icon(Icons.bookmark_outline),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: _busy ? null : () => _editLease(lease),
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Edit',
                      ),
                      IconButton(
                        onPressed: _busy ? null : () => _deleteLease(lease),
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Delete',
                      ),
                    ],
                  ),
                ),
          ],
        ),
        SectionCard(
          title: 'Active leases',
          subtitle: 'Addresses currently handed out by the server.',
          children: [
            if (data.leases.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No active leases.'),
              )
            else
              for (final lease in data.leases)
                SimpleListTile(
                  title: lease.hostname.isEmpty ? lease.ip : lease.hostname,
                  subtitle:
                      '${lease.ip} · ${lease.mac} · expires '
                      '${formatRelative(lease.expires)}',
                  leading: const Icon(Icons.devices_other_outlined),
                ),
          ],
        ),
        SectionCard(
          title: 'Danger zone',
          subtitle: 'These actions cannot be undone.',
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _resetConfig,
                icon: const Icon(Icons.restart_alt),
                label: const Text('Reset DHCP configuration'),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _resetLeases,
                icon: const Icon(Icons.delete_sweep_outlined),
                label: const Text('Reset leases'),
              ),
            ),
          ],
        ),
        SectionCard(
          title: 'Find active DHCP server',
          subtitle:
              'Probe an interface for another DHCP server before enabling '
              'AdGuard Home DHCP.',
          children: [
            _interfaceField(
              controller: _searchInterface,
              interfaces: interfaces,
              label: 'Interface to probe',
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _searching ? null : _findActive,
                icon: _searching
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.search),
                label: const Text('Search'),
              ),
            ),
            if (searchResult != null) ...[
              const Divider(height: 24),
              ..._searchRows(searchResult),
            ],
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(statusProvider);
    final dhcp = ref.watch(dhcpStatusProvider);
    final interfaces = ref.watch(dhcpInterfacesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('DHCP')),
      body: AsyncView<ServerStatus>(
        value: status,
        onRetry: () => ref.invalidate(statusProvider),
        builder: (context, value) {
          if (!value.dhcpAvailable) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: UnsupportedNotice(
                message:
                    'DHCP is not available on this server. AdGuard Home '
                    'returns 501 on Windows hosts, where this feature is '
                    'provided by the operating system.',
              ),
            );
          }
          return AsyncView<DhcpStatus>(
            value: dhcp,
            onRetry: () => ref.invalidate(dhcpStatusProvider),
            builder: (context, data) {
              if (!_initialized) _initFrom(data);
              return _buildForm(data, interfaces);
            },
          );
        },
      ),
    );
  }
}
