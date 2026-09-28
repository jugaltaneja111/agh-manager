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

class RewritesScreen extends ConsumerStatefulWidget {
  const RewritesScreen({super.key});

  @override
  ConsumerState<RewritesScreen> createState() => _RewritesScreenState();
}

class _RewritesScreenState extends ConsumerState<RewritesScreen> {
  Future<void> _openEditor({RewriteEntry? original}) async {
    final edited = await showDialog<RewriteEntry>(
      context: context,
      builder: (dialogContext) => _RewriteDialog(entry: original),
    );
    if (edited == null) return;
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      if (original == null) {
        await connection.api.rewrite.add(edited);
      } else {
        await connection.api.rewrite.update(
          RewriteUpdateRequest(target: original, update: edited),
        );
      }
      ref.invalidate(rewriteListProvider);
      if (!mounted) return;
      showMessage(
          context, original == null ? 'Rewrite added.' : 'Rewrite updated.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    }
  }

  Future<void> _setEnabled(RewriteEntry entry, bool value) async {
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.rewrite.update(
        RewriteUpdateRequest(
          target: entry,
          update: entry.copyWith(enabled: value),
        ),
      );
      ref.invalidate(rewriteListProvider);
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    }
  }

  Future<void> _delete(RewriteEntry entry) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete rewrite',
      message: 'Delete the rewrite for "${entry.domain}"?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.rewrite.delete(entry);
      ref.invalidate(rewriteListProvider);
      if (!mounted) return;
      showMessage(context, 'Rewrite deleted.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(rewriteListProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('DNS rewrites'),
        actions: [
          IconButton(
            tooltip: 'Rewrite settings',
            onPressed: () => context.push('/rewrites/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add rewrite',
        onPressed: () => _openEditor(),
        child: const Icon(Icons.add),
      ),
      body: AsyncView<List<RewriteEntry>>(
        value: entries,
        onRetry: () => ref.invalidate(rewriteListProvider),
        isEmpty: (list) => list.isEmpty,
        empty: EmptyState(
          icon: Icons.swap_horiz_outlined,
          title: 'No rewrites yet',
          message:
              'DNS rewrites map a domain to an IP address or another domain.',
          action: FilledButton.icon(
            onPressed: () => _openEditor(),
            icon: const Icon(Icons.add),
            label: const Text('Add rewrite'),
          ),
        ),
        builder: (context, list) => ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 88),
          itemCount: list.length,
          itemBuilder: (context, index) {
            final entry = list[index];
            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                title: Text(entry.domain),
                subtitle: Text(entry.answer),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: entry.enabled,
                      onChanged: (value) => _setEnabled(entry, value),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (value) {
                        switch (value) {
                          case 'edit':
                            _openEditor(original: entry);
                          case 'delete':
                            _delete(entry);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RewriteDialog extends StatefulWidget {
  const _RewriteDialog({this.entry});

  final RewriteEntry? entry;

  @override
  State<_RewriteDialog> createState() => _RewriteDialogState();
}

class _RewriteDialogState extends State<_RewriteDialog> {
  late final TextEditingController _domain;
  late final TextEditingController _answer;
  late bool _enabled;
  String? _error;

  @override
  void initState() {
    super.initState();
    _domain = TextEditingController(text: widget.entry?.domain ?? '');
    _answer = TextEditingController(text: widget.entry?.answer ?? '');
    _enabled = widget.entry?.enabled ?? true;
  }

  @override
  void dispose() {
    _domain.dispose();
    _answer.dispose();
    super.dispose();
  }

  void _submit() {
    final domain = _domain.text.trim();
    final answer = _answer.text.trim();
    if (domain.isEmpty || answer.isEmpty) {
      setState(() => _error = 'Domain and answer are both required.');
      return;
    }
    Navigator.of(context).pop(
      RewriteEntry(domain: domain, answer: answer, enabled: _enabled),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.entry == null;
    return AlertDialog(
      title: Text(isNew ? 'Add rewrite' : 'Edit rewrite'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LabeledTextField(
              label: 'Domain',
              controller: _domain,
              helperText: 'The domain to rewrite, for example example.local',
            ),
            LabeledTextField(
              label: 'Answer',
              controller: _answer,
              helperText: 'An IP address or another domain.',
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
            LabeledSwitch(
              title: 'Enabled',
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
            ),
            if (_error != null) InlineError(message: _error!),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(isNew ? 'Add' : 'Save'),
        ),
      ],
    );
  }
}
