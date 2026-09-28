import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../widgets/form_fields.dart';

class CheckHostScreen extends ConsumerStatefulWidget {
  const CheckHostScreen({super.key});

  @override
  ConsumerState<CheckHostScreen> createState() => _CheckHostScreenState();
}

class _CheckHostScreenState extends ConsumerState<CheckHostScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _client = TextEditingController();
  String? _qtype;

  bool _checking = false;
  FilterCheckHostResponse? _result;
  String? _error;

  static const List<String> _qtypes = [
    'A',
    'AAAA',
    'CNAME',
    'MX',
    'TXT',
    'NS',
    'PTR',
    'SOA',
    'SRV',
    'HTTPS',
    'ANY',
  ];

  @override
  void dispose() {
    _name.dispose();
    _client.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a host name to check.');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
      _result = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      final result = await connection.api.filtering.checkHost(
        name: name,
        client: _client.text,
        qtype: _qtype,
      );
      if (!mounted) return;
      setState(() => _result = result);
    } catch (error) {
      if (!mounted) return;
      setState(
          () => _error = error is AppError ? error.message : error.toString());
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Check host')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          SectionCard(
            title: 'Check filtering',
            subtitle:
                'Ask the server how it would filter a request for this host.',
            children: [
              LabeledTextField(
                label: 'Host name',
                controller: _name,
                keyboardType: TextInputType.url,
                helperText: 'For example example.org',
                onSubmitted: (_) => _check(),
              ),
              LabeledTextField(
                label: 'Client (optional)',
                controller: _client,
                helperText: 'ClientID or IP address of the requesting client.',
              ),
              LabeledDropdown<String>(
                label: 'Query type (optional)',
                value: _qtype,
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('Default'),
                  ),
                  for (final qtype in _qtypes)
                    DropdownMenuItem(value: qtype, child: Text(qtype)),
                ],
                onChanged: (value) => setState(() => _qtype = value),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _checking ? null : _check,
                icon: _checking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.travel_explore),
                label: const Text('Check'),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: InlineError(message: _error!),
            ),
          if (_result != null) _ResultCard(result: _result!),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final FilterCheckHostResponse result;

  @override
  Widget build(BuildContext context) {
    final blocked = FilteringReasons.isBlocked(result.reason);
    final rewritten = FilteringReasons.isRewrite(result.reason);
    return SectionCard(
      title: FilteringReasons.label(result.reason),
      subtitle: blocked
          ? 'This request would be blocked'
          : rewritten
              ? 'This request would be rewritten'
              : 'This request would be allowed',
      trailing: StatusPill(
        label: blocked ? 'blocked' : (rewritten ? 'rewritten' : 'allowed'),
        ok: !blocked,
        neutral: rewritten,
      ),
      children: [
        InfoRow(label: 'Reason', value: result.reason),
        if (result.serviceName != null && result.serviceName!.isNotEmpty)
          InfoRow(label: 'Blocked service', value: result.serviceName!),
        if (result.cname != null && result.cname!.isNotEmpty)
          InfoRow(label: 'CNAME', value: result.cname!),
        if (result.ipAddrs.isNotEmpty)
          InfoRow(label: 'Addresses', value: result.ipAddrs.join(', ')),
        if (result.rules.isNotEmpty)
          InfoRow(
            label: 'Matched rules',
            value: result.rules
                .map(
                  (rule) => rule.filterListId == null
                      ? rule.text
                      : '${rule.text}  (list ${rule.filterListId})',
                )
                .join('\n'),
            monospace: true,
          )
        else if (result.rule != null && result.rule!.isNotEmpty)
          InfoRow(label: 'Matched rule', value: result.rule!, monospace: true),
      ],
    );
  }
}
