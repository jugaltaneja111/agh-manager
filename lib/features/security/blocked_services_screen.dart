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

class BlockedServicesScreen extends ConsumerStatefulWidget {
  const BlockedServicesScreen({super.key});

  @override
  ConsumerState<BlockedServicesScreen> createState() =>
      _BlockedServicesScreenState();
}

class _BlockedServicesScreenState
    extends ConsumerState<BlockedServicesScreen> {
  final TextEditingController _timeZone = TextEditingController(text: 'Local');
  Set<String>? _selected;
  Schedule? _schedule;
  bool _saving = false;

  @override
  void dispose() {
    _timeZone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final selected = _selected;
    final schedule = _schedule;
    if (selected == null || schedule == null) return;
    final timeZone = _timeZone.text.trim();
    setState(() => _saving = true);
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.security.updateBlockedServices(
        BlockedServicesSchedule(
          schedule: schedule.withTimeZone(
            timeZone.isEmpty ? 'Local' : timeZone,
          ),
          ids: selected.toList(growable: false),
        ),
      );
      ref.invalidate(blockedServicesProvider);
      if (!mounted) return;
      showMessage(context, 'Blocked services saved.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  TimeOfDay _timeOfDayFromMillis(double millis) {
    final minutes = (millis / 60000).round();
    return TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60);
  }

  String _describeRange(DayRange? range) {
    if (range == null || range.isEmpty) return 'Not blocked';
    return '${formatClockFromDayMillis(range.start)}'
        '–'
        '${formatClockFromDayMillis(range.end)}';
  }

  Future<void> _editDay(String key) async {
    final schedule = _schedule;
    if (schedule == null) return;
    final existing = schedule.rangeFor(key);
    final hasRange = existing != null && !existing.isEmpty;
    final start = await showTimePicker(
      context: context,
      initialTime: hasRange
          ? _timeOfDayFromMillis(existing.start)
          : const TimeOfDay(hour: 0, minute: 0),
    );
    if (start == null) return;
    if (!mounted) return;
    final end = await showTimePicker(
      context: context,
      initialTime: hasRange
          ? _timeOfDayFromMillis(existing.end)
          : const TimeOfDay(hour: 23, minute: 59),
    );
    if (end == null) return;
    setState(() {
      _schedule = schedule.withRange(
        key,
        DayRange(
          start: dayMillisFromClock(start.hour, start.minute).toDouble(),
          end: dayMillisFromClock(end.hour, end.minute).toDouble(),
        ),
      );
    });
  }

  void _clearDay(String key) {
    final schedule = _schedule;
    if (schedule == null) return;
    setState(() => _schedule = schedule.withRange(key, const DayRange()));
  }

  Widget _sectionHeader(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }

  Widget _buildList(BuildContext context, BlockedServicesAll all) {
    final selected = _selected!;
    final schedule = _schedule!;
    final knownGroups = all.groups.map((group) => group.id).toSet();
    final sections = <MapEntry<String, List<BlockedService>>>[];
    for (final group in all.groups) {
      final items = all.blockedServices
          .where((service) => service.groupId == group.id)
          .toList(growable: false);
      if (items.isNotEmpty) {
        sections.add(MapEntry(group.id, items));
      }
    }
    final other = all.blockedServices
        .where(
          (service) =>
              service.groupId == null ||
              service.groupId!.isEmpty ||
              !knownGroups.contains(service.groupId),
        )
        .toList(growable: false);
    if (other.isNotEmpty) {
      sections.add(MapEntry('Other', other));
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        for (final section in sections) ...[
          _sectionHeader(context, section.key),
          for (final service in section.value)
            CheckboxListTile(
              title: Text(service.name.isEmpty ? service.id : service.name),
              value: selected.contains(service.id),
              onChanged: (value) {
                setState(() {
                  if (value ?? false) {
                    selected.add(service.id);
                  } else {
                    selected.remove(service.id);
                  }
                });
              },
            ),
        ],
        const Divider(height: 24),
        _sectionHeader(context, 'Schedule'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: LabeledTextField(
            label: 'Time zone',
            controller: _timeZone,
            helperText: "Use 'Local' or an IANA name such as Europe/Berlin.",
          ),
        ),
        for (final key in Schedule.dayKeys)
          ListTile(
            title: Text(Schedule.dayLabel(key)),
            subtitle: Text(_describeRange(schedule.rangeFor(key))),
            onTap: () => _editDay(key),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (schedule.rangeFor(key)?.isEmpty == false)
                  IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close),
                    onPressed: () => _clearDay(key),
                  ),
                const Icon(Icons.schedule),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final allAsync = ref.watch(blockedServicesAllProvider);
    final scheduleAsync = ref.watch(blockedServicesProvider);
    final loaded = scheduleAsync.valueOrNull;
    if (loaded != null && _schedule == null) {
      _schedule = loaded.schedule;
      _selected = loaded.ids.toSet();
      _timeZone.text = loaded.schedule.timeZone;
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Blocked services'),
        actions: [
          TextButton(
            onPressed: (_saving || _selected == null) ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: AsyncView<BlockedServicesAll>(
        value: allAsync,
        onRetry: () {
          ref.invalidate(blockedServicesAllProvider);
          ref.invalidate(blockedServicesProvider);
        },
        builder: (context, all) => AsyncView<BlockedServicesSchedule>(
          value: scheduleAsync,
          onRetry: () => ref.invalidate(blockedServicesProvider),
          builder: (context, _) => _buildList(context, all),
        ),
      ),
    );
  }
}
