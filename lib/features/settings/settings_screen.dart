import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../core/settings.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final profiles = ref.watch(profilesProvider);
    final active = ref.watch(activeProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('App settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          SectionCard(
            title: 'Appearance',
            children: [
              LabeledDropdown<AppThemeSetting>(
                label: 'Theme',
                value: settings.theme,
                items: [
                  for (final value in AppThemeSetting.values)
                    DropdownMenuItem(
                      value: value,
                      child: Text(value.label),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  ref.read(settingsProvider.notifier).setTheme(value);
                },
              ),
            ],
          ),
          SectionCard(
            title: 'Refresh',
            subtitle: 'Choose Off to stop automatic updates.',
            children: [
              LabeledDropdown<Duration>(
                label: 'Dashboard refresh',
                value: settings.dashboardRefresh,
                items: [
                  for (final value in kDashboardRefreshOptions)
                    DropdownMenuItem(
                      value: value,
                      child: Text(describeInterval(value)),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  ref
                      .read(settingsProvider.notifier)
                      .setDashboardRefresh(value);
                },
              ),
              LabeledDropdown<Duration>(
                label: 'Query log polling',
                value: settings.queryLogPoll,
                items: [
                  for (final value in kQueryLogPollOptions)
                    DropdownMenuItem(
                      value: value,
                      child: Text(describeInterval(value)),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  ref.read(settingsProvider.notifier).setQueryLogPoll(value);
                },
              ),
              LabeledDropdown<int>(
                label: 'Dashboard lookback',
                value: settings.dashboardHours,
                items: [
                  for (final hours in StatsSettings.dashboardHoursOptions)
                    DropdownMenuItem(
                      value: hours,
                      child: Text(_lookbackLabel(hours)),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  ref.read(settingsProvider.notifier).setDashboardHours(value);
                },
              ),
            ],
          ),
          SectionCard(
            title: 'Server',
            subtitle: 'The server AGH Manager reads from and controls.',
            children: [
              if (profiles.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('No servers added yet.'),
                )
              else
                LabeledDropdown<String>(
                  label: 'Active server',
                  value: active?.id,
                  items: [
                    for (final profile in profiles)
                      DropdownMenuItem(
                        value: profile.id,
                        child: Text(profile.name),
                      ),
                  ],
                  onChanged: (value) {
                    ref.read(settingsProvider.notifier).setActiveProfile(value);
                  },
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.dns_outlined),
                title: const Text('Manage server profiles'),
                subtitle: const Text('Add, edit or remove servers'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/profiles'),
              ),
            ],
          ),
          const _AdminProfileSection(),
          const _PasswordSection(),
          SectionCard(
            title: 'Danger zone',
            subtitle: 'These actions cannot be undone.',
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => _resetStatistics(context, ref),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Reset statistics'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _lookbackLabel(int hours) {
    if (hours == 1) return '1 hour';
    return '$hours hours';
  }

  Future<void> _resetStatistics(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmAction(
      context,
      title: 'Reset statistics',
      message:
          'Delete all DNS query statistics collected on the server? This cannot be undone.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.stats.reset();
      ref.invalidate(statsProvider);
      if (!context.mounted) return;
      showMessage(context, 'Statistics reset.');
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnack(context, error);
    }
  }
}

class _AdminProfileSection extends ConsumerStatefulWidget {
  const _AdminProfileSection();

  @override
  ConsumerState<_AdminProfileSection> createState() =>
      _AdminProfileSectionState();
}

class _AdminProfileSectionState extends ConsumerState<_AdminProfileSection> {
  final TextEditingController _name = TextEditingController();
  String _language = 'en';
  String _theme = 'auto';
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _apply(ProfileInfo info) {
    _name.text = info.name;
    _language =
        AppLanguages.codes.contains(info.language) ? info.language : 'en';
    _theme = ProfileThemes.values.contains(info.theme) ? info.theme : 'auto';
    _initialized = true;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      await connection.api.profile.update(
        ProfileUpdateRequest(
          name: _name.text.trim(),
          language: _language,
          theme: _theme,
        ),
      );
      ref.invalidate(profileInfoProvider);
      if (!mounted) return;
      showMessage(context, 'Admin profile saved.');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(profileInfoProvider);
    return SectionCard(
      title: 'Admin profile on this server',
      subtitle: 'Display name and interface language stored on AdGuard Home.',
      children: [
        AsyncView<ProfileInfo>(
          value: info,
          onRetry: () => ref.invalidate(profileInfoProvider),
          builder: (context, data) {
            if (!_initialized) _apply(data);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledTextField(
                  label: 'Display name',
                  controller: _name,
                ),
                LabeledDropdown<String>(
                  label: 'Language',
                  value: _language,
                  items: [
                    for (final code in AppLanguages.codes)
                      DropdownMenuItem(
                        value: code,
                        child: Text(AppLanguages.label(code)),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _language = value);
                  },
                ),
                LabeledDropdown<String>(
                  label: 'Theme',
                  value: _theme,
                  items: [
                    for (final value in ProfileThemes.values)
                      DropdownMenuItem(
                        value: value,
                        child: Text(ProfileThemes.label(value)),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _theme = value);
                  },
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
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
      ],
    );
  }
}

class _PasswordSection extends ConsumerStatefulWidget {
  const _PasswordSection();

  @override
  ConsumerState<_PasswordSection> createState() => _PasswordSectionState();
}

class _PasswordSectionState extends ConsumerState<_PasswordSection> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNext = true;
  bool _obscureConfirm = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final current = _current.text;
    final next = _next.text;
    final confirm = _confirm.text;
    if (current.isEmpty) {
      setState(() => _error = 'Enter the current password.');
      return;
    }
    if (next.length < 8) {
      setState(() => _error = 'The new password must be at least 8 characters.');
      return;
    }
    if (next != confirm) {
      setState(() => _error = 'The new passwords do not match.');
      return;
    }
    final confirmed = await confirmAction(
      context,
      title: 'Change admin password',
      message:
          'A wrong current password can lock the admin account out of AdGuard Home. Continue?',
      confirmLabel: 'Change',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      final info = await connection.api.profile.get();
      await connection.api.profile.update(
        ProfileUpdateRequest(
          name: info.name,
          language: info.language,
          theme: info.theme,
          oldPassword: current,
          newPassword: next,
        ),
      );
      ref.invalidate(profileInfoProvider);
      if (!mounted) return;
      _current.clear();
      _next.clear();
      _confirm.clear();
      showMessage(
        context,
        'Password changed. Verify the new password by refreshing the dashboard.',
      );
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
    return SectionCard(
      title: 'Change admin password',
      subtitle: 'A wrong current password can lock the account out of AdGuard Home.',
      children: [
        LabeledTextField(
          label: 'Current password',
          controller: _current,
          obscureText: _obscureCurrent,
          suffix: IconButton(
            onPressed: () =>
                setState(() => _obscureCurrent = !_obscureCurrent),
            icon: Icon(
              _obscureCurrent
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
        ),
        LabeledTextField(
          label: 'New password',
          controller: _next,
          obscureText: _obscureNext,
          helperText: 'At least 8 characters.',
          suffix: IconButton(
            onPressed: () => setState(() => _obscureNext = !_obscureNext),
            icon: Icon(
              _obscureNext
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
        ),
        LabeledTextField(
          label: 'Confirm new password',
          controller: _confirm,
          obscureText: _obscureConfirm,
          suffix: IconButton(
            onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
            icon: Icon(
              _obscureConfirm
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
        ),
        if (_error != null) InlineError(message: _error!),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.lock_reset),
            label: const Text('Change password'),
          ),
        ),
      ],
    );
  }
}
