import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class DnsSettingsScreen extends ConsumerStatefulWidget {
  const DnsSettingsScreen({super.key});

  @override
  ConsumerState<DnsSettingsScreen> createState() => _DnsSettingsScreenState();
}

class _DnsSettingsScreenState extends ConsumerState<DnsSettingsScreen> {
  final TextEditingController _upstreamTimeout = TextEditingController();
  final TextEditingController _blockedResponseTtl = TextEditingController();
  final TextEditingController _cacheSize = TextEditingController();
  final TextEditingController _cacheTtlMin = TextEditingController();
  final TextEditingController _cacheTtlMax = TextEditingController();
  final TextEditingController _ratelimit = TextEditingController();
  final TextEditingController _ratelimitV4 = TextEditingController();
  final TextEditingController _ratelimitV6 = TextEditingController();
  final TextEditingController _blockingIpv4 = TextEditingController();
  final TextEditingController _blockingIpv6 = TextEditingController();
  final TextEditingController _ednsCsCustomIp = TextEditingController();

  DnsConfig? _draft;
  bool _initialized = false;
  bool _saving = false;
  bool _testing = false;
  String? _error;

  @override
  void dispose() {
    _upstreamTimeout.dispose();
    _blockedResponseTtl.dispose();
    _cacheSize.dispose();
    _cacheTtlMin.dispose();
    _cacheTtlMax.dispose();
    _ratelimit.dispose();
    _ratelimitV4.dispose();
    _ratelimitV6.dispose();
    _blockingIpv4.dispose();
    _blockingIpv6.dispose();
    _ednsCsCustomIp.dispose();
    super.dispose();
  }

  void _initFrom(DnsConfig config) {
    _draft = config;
    _upstreamTimeout.text = config.upstreamTimeout.toString();
    _blockedResponseTtl.text = config.blockedResponseTtl.toString();
    _cacheSize.text = config.cacheSize.toString();
    _cacheTtlMin.text = config.cacheTtlMin.toString();
    _cacheTtlMax.text = config.cacheTtlMax.toString();
    _ratelimit.text = config.ratelimit.toString();
    _ratelimitV4.text = config.ratelimitSubnetLenIpv4.toString();
    _ratelimitV6.text = config.ratelimitSubnetLenIpv6.toString();
    _blockingIpv4.text = config.blockingIpv4;
    _blockingIpv6.text = config.blockingIpv6;
    _ednsCsCustomIp.text = config.ednsCsCustomIp;
    _initialized = true;
  }

  int _parseInt(TextEditingController controller, int fallback) {
    return int.tryParse(controller.text.trim()) ?? fallback;
  }

  DnsConfig _buildConfig() {
    final draft = _draft!;
    return draft.copyWith(
      upstreamTimeout: _parseInt(_upstreamTimeout, draft.upstreamTimeout),
      blockedResponseTtl: _parseInt(
        _blockedResponseTtl,
        draft.blockedResponseTtl,
      ),
      cacheSize: _parseInt(_cacheSize, draft.cacheSize),
      cacheTtlMin: _parseInt(_cacheTtlMin, draft.cacheTtlMin),
      cacheTtlMax: _parseInt(_cacheTtlMax, draft.cacheTtlMax),
      ratelimit: _parseInt(_ratelimit, draft.ratelimit),
      ratelimitSubnetLenIpv4: _parseInt(
        _ratelimitV4,
        draft.ratelimitSubnetLenIpv4,
      ),
      ratelimitSubnetLenIpv6: _parseInt(
        _ratelimitV6,
        draft.ratelimitSubnetLenIpv6,
      ),
      blockingIpv4: _blockingIpv4.text.trim(),
      blockingIpv6: _blockingIpv6.text.trim(),
      ednsCsCustomIp: _ednsCsCustomIp.text.trim(),
    );
  }

  bool get _cacheInvalid =>
      (_draft?.cacheEnabled ?? false) && _parseInt(_cacheSize, 0) <= 0;

  Future<void> _editList(
    String title,
    List<String> current,
    void Function(List<String> values) apply,
  ) async {
    final result = await editStringList(
      context,
      title: title,
      initial: current,
      helperText: 'One entry per line.',
    );
    if (result == null || !mounted) return;
    setState(() => apply(result));
  }

  Future<void> _save() async {
    if (_draft == null) return;
    final config = _buildConfig();
    if (config.cacheEnabled && config.cacheSize <= 0) {
      setState(() {
        _error =
            'The cache size must be greater than zero when the cache is enabled.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.global.setDnsConfig(config);
      ref.invalidate(dnsConfigProvider);
      if (!mounted) return;
      showMessage(context, 'DNS settings saved.');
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
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _testUpstreams() async {
    setState(() {
      _testing = true;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      final config = _buildConfig();
      final result = await connection.api.global.testUpstreamDns(
        UpstreamTestRequest(
          upstreamDns: config.upstreamDns,
          bootstrapDns: config.bootstrapDns,
          fallbackDns: config.fallbackDns,
          privateUpstream: config.localPtrUpstreams,
        ),
      );
      if (!mounted) return;
      await _showTestResult(result);
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _showTestResult(Map<String, String> result) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Upstream test results'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (result.isEmpty)
                  const Text('The server returned no results.')
                else
                  for (final entry in result.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            entry.value == 'OK'
                                ? Icons.check_circle
                                : Icons.error,
                            size: 20,
                            color: entry.value == 'OK'
                                ? Colors.green
                                : Theme.of(dialogContext).colorScheme.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SelectableText(
                              entry.key,
                              style: const TextStyle(fontFamily: 'monospace'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            entry.value,
                            style: TextStyle(
                              color: entry.value == 'OK'
                                  ? Colors.green
                                  : Theme.of(dialogContext).colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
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
  }

  Widget _buildForm() {
    final draft = _draft!;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        SectionCard(
          title: 'Upstreams',
          subtitle: 'Servers used to resolve queries.',
          children: [
            ChipListEditor(
              label: 'Upstream DNS servers',
              values: draft.upstreamDns,
              helperText: 'Plain addresses, DoH, DoT, DoQ or SDNS stamps.',
              onEdit: () => _editList(
                'Upstream DNS servers',
                draft.upstreamDns,
                (values) => _draft = _draft!.copyWith(upstreamDns: values),
              ),
            ),
            ChipListEditor(
              label: 'Bootstrap DNS servers',
              values: draft.bootstrapDns,
              helperText:
                  'Used to resolve host names of DoH and DoT upstreams.',
              onEdit: () => _editList(
                'Bootstrap DNS servers',
                draft.bootstrapDns,
                (values) => _draft = _draft!.copyWith(bootstrapDns: values),
              ),
            ),
            ChipListEditor(
              label: 'Fallback DNS servers',
              values: draft.fallbackDns,
              onEdit: () => _editList(
                'Fallback DNS servers',
                draft.fallbackDns,
                (values) => _draft = _draft!.copyWith(fallbackDns: values),
              ),
            ),
            LabeledDropdown<String>(
              label: 'Upstream mode',
              value: draft.effectiveUpstreamMode,
              items: [
                for (final mode in DnsConfig.upstreamModes)
                  DropdownMenuItem(
                    value: mode,
                    child: Text(DnsConfig.upstreamModeLabel(mode)),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _draft = _draft!.copyWith(upstreamMode: value));
              },
            ),
            LabeledTextField(
              label: 'Upstream timeout (seconds)',
              controller: _upstreamTimeout,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _testing ? null : _testUpstreams,
                icon: _testing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.speed),
                label: const Text('Test upstreams'),
              ),
            ),
          ],
        ),
        SectionCard(
          title: 'Private reverse DNS',
          subtitle: 'Reverse lookups for private address ranges.',
          children: [
            LabeledSwitch(
              title: 'Use private reverse DNS resolvers',
              value: draft.usePrivatePtrResolvers,
              onChanged: (value) => setState(
                () => _draft = _draft!.copyWith(usePrivatePtrResolvers: value),
              ),
            ),
            ChipListEditor(
              label: 'Local PTR upstreams',
              values: draft.localPtrUpstreams,
              helperText: 'Resolvers used for private PTR queries.',
              onEdit: () => _editList(
                'Local PTR upstreams',
                draft.localPtrUpstreams,
                (values) =>
                    _draft = _draft!.copyWith(localPtrUpstreams: values),
              ),
            ),
            LabeledSwitch(
              title: 'Resolve clients from PTR records',
              value: draft.resolveClients,
              onChanged: (value) => setState(
                () => _draft = _draft!.copyWith(resolveClients: value),
              ),
            ),
          ],
        ),
        SectionCard(
          title: 'Blocking',
          subtitle: 'Response sent for blocked domains.',
          children: [
            LabeledDropdown<String>(
              label: 'Blocking mode',
              value: draft.blockingMode,
              items: [
                for (final mode in DnsConfig.blockingModes)
                  DropdownMenuItem(
                    value: mode,
                    child: Text(DnsConfig.blockingModeLabel(mode)),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _draft = _draft!.copyWith(blockingMode: value));
              },
            ),
            if (draft.blockingMode == 'custom_ip') ...[
              LabeledTextField(
                label: 'Blocking IPv4 address',
                controller: _blockingIpv4,
              ),
              LabeledTextField(
                label: 'Blocking IPv6 address',
                controller: _blockingIpv6,
              ),
            ],
            LabeledTextField(
              label: 'Blocked response TTL (seconds)',
              controller: _blockedResponseTtl,
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        SectionCard(
          title: 'Cache',
          subtitle: 'DNS cache size and TTL bounds.',
          children: [
            LabeledSwitch(
              title: 'Enable cache',
              value: draft.cacheEnabled,
              onChanged: (value) => setState(
                () => _draft = _draft!.copyWith(cacheEnabled: value),
              ),
            ),
            LabeledTextField(
              label: 'Cache size (bytes)',
              controller: _cacheSize,
              keyboardType: TextInputType.number,
              helperText: formatBytes(_parseInt(_cacheSize, draft.cacheSize)),
            ),
            LabeledTextField(
              label: 'Minimum TTL (seconds)',
              controller: _cacheTtlMin,
              keyboardType: TextInputType.number,
            ),
            LabeledTextField(
              label: 'Maximum TTL (seconds)',
              controller: _cacheTtlMax,
              keyboardType: TextInputType.number,
            ),
            LabeledSwitch(
              title: 'Optimistic cache',
              value: draft.cacheOptimistic,
              onChanged: (value) => setState(
                () => _draft = _draft!.copyWith(cacheOptimistic: value),
              ),
            ),
            if (_cacheInvalid)
              const InlineError(
                message:
                    'The cache size must be greater than zero when the '
                    'cache is enabled.',
              ),
          ],
        ),
        SectionCard(
          title: 'Rate limit',
          subtitle: 'Maximum number of requests per second per client.',
          children: [
            LabeledTextField(
              label: 'Requests per second',
              controller: _ratelimit,
              keyboardType: TextInputType.number,
              helperText: 'Set to 0 to disable rate limiting.',
            ),
            LabeledTextField(
              label: 'IPv4 subnet length',
              controller: _ratelimitV4,
              keyboardType: TextInputType.number,
            ),
            LabeledTextField(
              label: 'IPv6 subnet length',
              controller: _ratelimitV6,
              keyboardType: TextInputType.number,
            ),
            ChipListEditor(
              label: 'Rate limit whitelist',
              values: draft.ratelimitWhitelist,
              helperText: 'Clients exempt from rate limiting.',
              onEdit: () => _editList(
                'Rate limit whitelist',
                draft.ratelimitWhitelist,
                (values) =>
                    _draft = _draft!.copyWith(ratelimitWhitelist: values),
              ),
            ),
          ],
        ),
        SectionCard(
          title: 'Other',
          children: [
            LabeledSwitch(
              title: 'Enable DNSSEC',
              value: draft.dnssecEnabled,
              onChanged: (value) => setState(
                () => _draft = _draft!.copyWith(dnssecEnabled: value),
              ),
            ),
            LabeledSwitch(
              title: 'Disable IPv6',
              value: draft.disableIpv6,
              onChanged: (value) =>
                  setState(() => _draft = _draft!.copyWith(disableIpv6: value)),
            ),
            LabeledSwitch(
              title: 'Enable EDNS client subnet',
              value: draft.ednsCsEnabled,
              onChanged: (value) => setState(
                () => _draft = _draft!.copyWith(ednsCsEnabled: value),
              ),
            ),
            LabeledSwitch(
              title: 'Use custom EDNS client subnet',
              value: draft.ednsCsUseCustom,
              enabled: draft.ednsCsEnabled,
              onChanged: (value) => setState(
                () => _draft = _draft!.copyWith(ednsCsUseCustom: value),
              ),
            ),
            if (draft.ednsCsEnabled && draft.ednsCsUseCustom)
              LabeledTextField(
                label: 'Custom EDNS client subnet IP',
                controller: _ednsCsCustomIp,
              ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: InlineError(message: _error!),
          ),
        const SizedBox(height: 24),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DNS settings'),
        actions: [
          TextButton(
            onPressed: (_saving || _draft == null) ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: AsyncView<DnsConfig>(
        value: ref.watch(dnsConfigProvider),
        onRetry: () => ref.invalidate(dnsConfigProvider),
        builder: (context, data) {
          if (!_initialized) _initFrom(data);
          return _buildForm();
        },
      ),
    );
  }
}
