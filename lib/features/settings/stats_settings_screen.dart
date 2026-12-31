import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class StatsSettingsScreen extends ConsumerStatefulWidget {
  const StatsSettingsScreen({super.key});

  @override
  ConsumerState<StatsSettingsScreen> createState() =>
      _StatsSettingsScreenState();
}

class _StatsSettingsScreenState extends ConsumerState<StatsSettingsScreen> {
  static const int _dayMillis = 86400000;

  bool _enabled = true;
  int _retentionDays = 0;
  List<String> _ignored = const [];
  bool _ignoredEnabled = false;
  bool _initialized = false;
  bool _saving = false;
  String? _error;

  int _nearestDays(double milliseconds) {
    return StatsSettings.intervalOptions.reduce(
      (a, b) =>
          (b * _dayMillis - milliseconds).abs() <
              (a * _dayMillis - milliseconds).abs()
          ? b
          : a,
    );
  }

  void _apply(StatsSettings settings) {
    _enabled = settings.enabled;
    _retentionDays = _nearestDays(settings.interval);
    _ignored = List<String>.of(settings.ignored);
    _ignoredEnabled = settings.ignoredEnabled;
    _initialized = true;
  }

  Future<void> _editIgnored() async {
    final result = await editStringList(
      context,
      title: 'Ignored domains',
      initial: _ignored,
      label: 'One domain per line',
      helperText: 'Queries to these domains are excluded from statistics.',
    );
    if (result == null) return;
    setState(() => _ignored = result);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.stats.updateConfig(
        StatsSettings(
          enabled: _enabled,
          interval: (_retentionDays * _dayMillis).toDouble(),
          ignored: _ignored,
          ignoredEnabled: _ignoredEnabled,
        ),
      );
      ref.invalidate(statsSettingsProvider);
      if (!mounted) return;
      showMessage(context, 'Statistics settings saved.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is AppError ? error.message : error.toString();
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(statsSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Statistics settings')),
      body: AsyncView<StatsSettings>(
        value: settings,
        onRetry: () => ref.invalidate(statsSettingsProvider),
        builder: (context, data) {
          if (!_initialized) _apply(data);
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              SectionCard(
                title: 'Collection',
                subtitle: 'Statistics retention and what is stored.',
                children: [
                  LabeledSwitch(
                    title: 'Collect statistics',
                    subtitle: 'Store anonymised query counters on the server.',
                    value: _enabled,
                    onChanged: (value) => setState(() => _enabled = value),
                  ),
                  LabeledDropdown<int>(
                    label: 'Retention interval',
                    value: _retentionDays,
                    items: [
                      for (final days in StatsSettings.intervalOptions)
                        DropdownMenuItem(
                          value: days,
                          child: Text(StatsSettings.intervalLabel(days)),
                        ),
                    ],
                    onChanged: _enabled
                        ? (value) {
                            if (value == null) return;
                            setState(() => _retentionDays = value);
                          }
                        : null,
                  ),
                ],
              ),
              SectionCard(
                title: 'Ignored domains',
                children: [
                  ChipListEditor(
                    label: 'Ignored domains',
                    values: _ignored,
                    helperText:
                        'Queries to these domains are excluded from statistics.',
                    onEdit: _editIgnored,
                  ),
                  LabeledSwitch(
                    title: 'Enable ignored domains',
                    subtitle: 'Apply the list above to statistics collection.',
                    value: _ignoredEnabled,
                    onChanged: (value) =>
                        setState(() => _ignoredEnabled = value),
                  ),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: InlineError(message: _error!),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
