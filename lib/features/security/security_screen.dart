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

String _blockedServicesLabel(int count) =>
    count == 1 ? '1 service blocked' : '$count services blocked';

class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(blockedServicesProvider);
    final count = blocked.valueOrNull?.ids.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Security')),
      body: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        children: [
          const _SafeBrowsingSection(),
          const _ParentalSection(),
          const _SafeSearchSection(),
          SectionCard(
            title: 'Blocked services',
            subtitle: count == null ? null : _blockedServicesLabel(count),
            children: [
              SimpleListTile(
                title: 'Manage blocked services',
                subtitle: 'Pick services and configure a blocking schedule.',
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/security/blocked-services'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SafeBrowsingSection extends ConsumerStatefulWidget {
  const _SafeBrowsingSection({super.key});

  @override
  ConsumerState<_SafeBrowsingSection> createState() =>
      _SafeBrowsingSectionState();
}

class _SafeBrowsingSectionState extends ConsumerState<_SafeBrowsingSection> {
  bool? _enabled;
  bool _busy = false;

  Future<void> _toggle(bool value) async {
    setState(() {
      _enabled = value;
      _busy = true;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.security.setSafeBrowsingEnabled(value);
      ref.invalidate(safeBrowsingStatusProvider);
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(safeBrowsingStatusProvider);
    return SectionCard(
      title: 'Safe browsing',
      subtitle: 'Blocks requests to known malicious and phishing domains.',
      children: [
        AsyncView<ModuleStatus>(
          value: status,
          onRetry: () => ref.invalidate(safeBrowsingStatusProvider),
          builder: (context, data) {
            _enabled ??= data.enabled;
            return LabeledSwitch(
              title: 'Safe browsing',
              value: _enabled!,
              enabled: !_busy,
              onChanged: _toggle,
            );
          },
        ),
      ],
    );
  }
}

class _ParentalSection extends ConsumerStatefulWidget {
  const _ParentalSection({super.key});

  @override
  ConsumerState<_ParentalSection> createState() => _ParentalSectionState();
}

class _ParentalSectionState extends ConsumerState<_ParentalSection> {
  bool? _enabled;
  double? _sensitivity;
  bool _saving = false;

  Future<void> _save() async {
    final enabled = _enabled;
    if (enabled == null) return;
    final sensitivity =
        (_sensitivity ?? ParentalStatus.minSensitivity.toDouble()).round();
    setState(() => _saving = true);
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      if (enabled) {
        await connection.api.security
            .setParentalEnabled(true, sensitivity: sensitivity);
      } else {
        await connection.api.security.setParentalEnabled(false);
      }
      ref.invalidate(parentalStatusProvider);
      if (!mounted) return;
      showMessage(context, 'Parental control saved.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(parentalStatusProvider);
    return SectionCard(
      title: 'Parental control',
      subtitle:
          'Blocks adult content and enforces safe search on search engines.',
      children: [
        AsyncView<ParentalStatus>(
          value: status,
          onRetry: () => ref.invalidate(parentalStatusProvider),
          builder: (context, data) {
            _enabled ??= data.enabled;
            _sensitivity ??= data.sensitivity.toDouble();
            final min = ParentalStatus.minSensitivity.toDouble();
            final max = ParentalStatus.maxSensitivity.toDouble();
            final enabled = _enabled!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledSwitch(
                  title: 'Parental control',
                  value: enabled,
                  enabled: !_saving,
                  onChanged: (value) => setState(() => _enabled = value),
                ),
                LabeledSlider(
                  label: 'Sensitivity',
                  value: _sensitivity!.clamp(min, max).toDouble(),
                  min: min,
                  max: max,
                  divisions:
                      ParentalStatus.maxSensitivity - ParentalStatus.minSensitivity,
                  enabled: enabled && !_saving,
                  onChanged: (value) => setState(() => _sensitivity = value),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('Save'),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SafeSearchSection extends ConsumerStatefulWidget {
  const _SafeSearchSection({super.key});

  @override
  ConsumerState<_SafeSearchSection> createState() => _SafeSearchSectionState();
}

class _SafeSearchSectionState extends ConsumerState<_SafeSearchSection> {
  SafeSearchConfig? _config;
  bool _saving = false;

  Future<void> _save() async {
    final config = _config;
    if (config == null) return;
    setState(() => _saving = true);
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.security.updateSafeSearch(config);
      ref.invalidate(safeSearchStatusProvider);
      if (!mounted) return;
      showMessage(context, 'Safe search settings saved.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(safeSearchStatusProvider);
    return SectionCard(
      title: 'Safe search',
      subtitle: 'Forces safe search on the supported search engines.',
      children: [
        AsyncView<SafeSearchConfig>(
          value: status,
          onRetry: () => ref.invalidate(safeSearchStatusProvider),
          builder: (context, data) {
            _config ??= data;
            final config = _config!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledSwitch(
                  title: 'Safe search',
                  value: config.enabled,
                  enabled: !_saving,
                  onChanged: (value) => setState(
                    () => _config = config.copyWith(enabled: value),
                  ),
                ),
                for (final engine in SafeSearchConfig.engines)
                  LabeledSwitch(
                    title: SafeSearchConfig.engineLabel(engine),
                    value: config.engineEnabled(engine),
                    enabled: !_saving,
                    onChanged: (value) => setState(
                      () => _config = config.withEngine(engine, value),
                    ),
                  ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: const Text('Save'),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
