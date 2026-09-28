import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class RewriteSettingsScreen extends ConsumerStatefulWidget {
  const RewriteSettingsScreen({super.key});

  @override
  ConsumerState<RewriteSettingsScreen> createState() =>
      _RewriteSettingsScreenState();
}

class _RewriteSettingsScreenState extends ConsumerState<RewriteSettingsScreen> {
  bool? _enabled;
  bool _saving = false;

  Future<void> _save() async {
    final enabled = _enabled;
    if (enabled == null) return;
    setState(() => _saving = true);
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.rewrite.updateSettings(
        RewriteSettings(enabled: enabled),
      );
      ref.invalidate(rewriteSettingsProvider);
      if (!mounted) return;
      showMessage(context, 'Rewrite settings saved.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(rewriteSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Rewrite settings')),
      body: AsyncView<RewriteSettings>(
        value: settings,
        onRetry: () => ref.invalidate(rewriteSettingsProvider),
        builder: (context, data) {
          _enabled ??= data.enabled;
          return ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            children: [
              SectionCard(
                title: 'DNS rewrites',
                subtitle:
                    'When disabled the server ignores every rewrite rule.',
                children: [
                  LabeledSwitch(
                    title: 'Rewrites enabled',
                    value: _enabled!,
                    enabled: !_saving,
                    onChanged: (value) => setState(() => _enabled = value),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
