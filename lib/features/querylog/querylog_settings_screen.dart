import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class QueryLogSettingsScreen extends ConsumerStatefulWidget {
  const QueryLogSettingsScreen({super.key});

  @override
  ConsumerState<QueryLogSettingsScreen> createState() =>
      _QueryLogSettingsScreenState();
}

class _QueryLogSettingsScreenState
    extends ConsumerState<QueryLogSettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(queryLogSettingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Query log settings')),
      body: AsyncView<QueryLogSettings>(
        value: settings,
        onRetry: () => ref.invalidate(queryLogSettingsProvider),
        builder: (context, data) => _SettingsForm(initial: data),
      ),
    );
  }
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({required this.initial});

  final QueryLogSettings initial;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  late bool _enabled;
  late double _intervalDays;
  late bool _anonymize;
  late List<String> _ignored;
  late bool _ignoredEnabled;

  static const List<double> _options = [0.25, 1, 7, 30, 90];

  @override
  void initState() {
    super.initState();
    _enabled = widget.initial.enabled;
    _anonymize = widget.initial.anonymizeClientIp;
    _ignored = [...widget.initial.ignored];
    _ignoredEnabled = widget.initial.ignoredEnabled;
    _intervalDays = _closestOption(widget.initial.interval / 86400000);
  }

  static double _closestOption(double days) {
    return _options.reduce(
      (a, b) => (b - days).abs() < (a - days).abs() ? b : a,
    );
  }

  Future<void> _save() async {
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.queryLog.updateConfig(
        QueryLogSettings(
          enabled: _enabled,
          interval: _intervalDays * 86400000,
          anonymizeClientIp: _anonymize,
          ignored: _ignored,
          ignoredEnabled: _ignoredEnabled,
        ),
      );
      ref.invalidate(queryLogSettingsProvider);
      if (!mounted) return;
      showMessage(context, 'Query log settings saved.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        SectionCard(
          title: 'Log storage',
          subtitle:
              'AdGuard Home keeps entries for the selected period and then '
              'rotates them.',
          children: [
            LabeledSwitch(
              title: 'Enable query log',
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
            ),
            LabeledDropdown<double>(
              label: 'Retention period',
              value: _intervalDays,
              items: [
                for (final option in _options)
                  DropdownMenuItem(
                    value: option,
                    child: Text(QueryLogSettings.intervalLabel(option)),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _intervalDays = value);
              },
            ),
            LabeledSwitch(
              title: 'Anonymise client IP addresses',
              subtitle:
                  'Masks the last part of every client address in the log.',
              value: _anonymize,
              onChanged: (value) => setState(() => _anonymize = value),
            ),
          ],
        ),
        SectionCard(
          title: 'Ignored domains',
          subtitle: 'Queries for these host names are not written to the log.',
          children: [
            LabeledSwitch(
              title: 'Use the ignore list',
              value: _ignoredEnabled,
              onChanged: (value) => setState(() => _ignoredEnabled = value),
            ),
            ChipListEditor(
              label: 'Domains',
              values: _ignored,
              emptyText: 'No domains ignored',
              onEdit: () async {
                final result = await editStringList(
                  context,
                  title: 'Ignored domains',
                  initial: _ignored,
                  helperText: 'One host name per line.',
                );
                if (result == null) return;
                setState(() => _ignored = result);
              },
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save'),
          ),
        ),
      ],
    );
  }
}
