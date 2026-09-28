import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class RulesEditorScreen extends ConsumerStatefulWidget {
  const RulesEditorScreen({super.key});

  @override
  ConsumerState<RulesEditorScreen> createState() => _RulesEditorScreenState();
}

class _RulesEditorScreenState extends ConsumerState<RulesEditorScreen> {
  @override
  Widget build(BuildContext context) {
    final status = ref.watch(filteringStatusProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Custom rules')),
      body: AsyncView<FilterStatus>(
        value: status,
        onRetry: () => ref.invalidate(filteringStatusProvider),
        builder: (context, data) => _RulesForm(
          initialRules: data.userRules,
          filteringEnabled: data.enabled,
        ),
      ),
    );
  }
}

class _RulesForm extends ConsumerStatefulWidget {
  const _RulesForm(
      {required this.initialRules, required this.filteringEnabled});

  final List<String> initialRules;
  final bool filteringEnabled;

  @override
  ConsumerState<_RulesForm> createState() => _RulesFormState();
}

class _RulesFormState extends ConsumerState<_RulesForm> {
  late final TextEditingController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialRules.join('\n'));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<String> get _rules => _controller.text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList(growable: false);

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.filtering.setRules(_rules);
      ref.invalidate(filteringStatusProvider);
      if (!mounted) return;
      showMessage(context, 'Custom rules saved.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        if (!widget.filteringEnabled)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: InlineError(
              message:
                  'Filtering is currently disabled on this server. Custom rules '
                  'are stored but not applied until it is enabled again.',
            ),
          ),
        SectionCard(
          title: 'Rules',
          subtitle:
              '||example.org^ blocks a domain, @@||example.org^ allows it, '
              '! starts a comment.',
          children: [
            TextField(
              controller: _controller,
              maxLines: null,
              minLines: 14,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
                hintText:
                    '||ads.example.com^\n@@||cdn.example.com^\n!# comment',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_rules.length} rules',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: const Text('Save rules'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
