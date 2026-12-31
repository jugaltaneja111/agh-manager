import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../core/http_client.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/form_fields.dart';

class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key, this.profile});

  final ServerProfile? profile;

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  late final TextEditingController _name;
  late final TextEditingController _baseUrl;
  late final TextEditingController _username;
  late final TextEditingController _password;

  String? _pinnedCertificateSha256;
  bool _legacyAllowBadCertificate = false;
  bool _obscurePassword = true;
  bool _saving = false;
  bool _testing = false;
  bool _probingCertificate = false;
  String? _error;
  ConnectionCheckResult? _testResult;
  String? _initialPassword;

  bool get _isNew => widget.profile == null;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _name = TextEditingController(text: profile?.name ?? '');
    _baseUrl = TextEditingController(text: profile?.baseUrl ?? 'http://');
    _username = TextEditingController(text: profile?.username ?? 'admin');
    _password = TextEditingController();
    _pinnedCertificateSha256 = profile?.pinnedCertificateSha256;
    _legacyAllowBadCertificate = profile?.allowBadCertificate ?? false;
    if (profile != null) {
      _loadPassword(profile.id);
    }
  }

  Future<void> _loadPassword(String id) async {
    final password = await ref.read(profilesProvider.notifier).passwordFor(id);
    if (!mounted) return;
    setState(() => _initialPassword = password);
  }

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  ServerProfile _buildProfile() {
    final existing = widget.profile;
    final baseUrl = normalizeBaseUrl(_baseUrl.text);
    final urlChanged = existing != null && existing.baseUrl != baseUrl;
    return ServerProfile(
      id: existing?.id ?? ServerProfile.newId(),
      name: _name.text.trim(),
      baseUrl: baseUrl,
      username: _username.text.trim(),
      allowBadCertificate: false,
      pinnedCertificateSha256: urlChanged ? null : _pinnedCertificateSha256,
      lastConnectedAt: existing?.lastConnectedAt,
      lastVersion: existing?.lastVersion,
    );
  }

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Give this server a name.';
    final raw = _baseUrl.text.trim();
    if (raw.contains('://')) {
      final scheme = Uri.tryParse(raw)?.scheme.toLowerCase() ?? '';
      if (scheme != 'http' && scheme != 'https') {
        return 'Use an http or https address.';
      }
    }
    if (normalizeBaseUrl(_baseUrl.text).isEmpty) {
      return 'Enter a valid address, for example http://192.168.1.10:3000';
    }
    if (_username.text.trim().isEmpty) return 'Enter the admin user name.';
    if (_isNew && _password.text.isEmpty) return 'Enter the admin password.';
    return null;
  }

  Future<bool> _confirmCleartextIfNeeded(String baseUrl) async {
    if (!isCleartextNonLocalUrl(baseUrl)) return true;
    return confirmAction(
      context,
      title: 'Unencrypted connection',
      message:
          'This address uses plain HTTP to a host that is not on the local '
          'network. The admin password and DNS settings will travel without '
          'encryption. Continue only if you understand that risk.',
      confirmLabel: 'Save anyway',
      destructive: true,
    );
  }

  Future<void> _trustCertificate() async {
    final validation = _validate();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    final baseUrl = normalizeBaseUrl(_baseUrl.text);
    if (!baseUrl.startsWith('https://')) {
      setState(() => _error = 'Certificate trust is only used with HTTPS.');
      return;
    }
    setState(() {
      _probingCertificate = true;
      _error = null;
    });
    try {
      final presented = await probePresentedCertificate(baseUrl);
      if (!mounted) return;
      final accepted = await confirmAction(
        context,
        title: 'Trust this certificate?',
        message:
            'Subject: ${presented.subject}\n'
            'Issuer: ${presented.issuer}\n'
            'SHA-256: ${presented.formattedFingerprint}\n\n'
            '${presented.trustedBySystem ? 'The system already trusts this certificate. Pinning it still rejects any other certificate later.\n\n' : 'The system does not trust this certificate. Trust it only if you recognise this fingerprint.\n\n'}'
            'AGH Manager will accept only this certificate for the server.',
        confirmLabel: 'Trust certificate',
      );
      if (!accepted || !mounted) return;
      setState(() {
        _pinnedCertificateSha256 = presented.sha256Hex;
        _legacyAllowBadCertificate = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error is AppError ? error.message : error.toString(),
      );
    } finally {
      if (mounted) setState(() => _probingCertificate = false);
    }
  }

  Future<void> _test() async {
    final validation = _validate();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _testing = true;
      _error = null;
      _testResult = null;
    });
    try {
      final result = await ref
          .read(profilesProvider.notifier)
          .test(
            _buildProfile(),
            password: _password.text.isEmpty
                ? (_initialPassword ?? '')
                : _password.text,
          );
      if (!mounted) return;
      setState(() => _testResult = result);
      final existing = widget.profile;
      if (existing != null) {
        await ref
            .read(profilesProvider.notifier)
            .markConnected(existing.id, result.version);
      }
    } catch (error) {
      if (!mounted) return;
      final mapped = error is AppError ? error : mapError(error);
      setState(() => _error = mapped.message);
      if (mapped.kind == AppErrorKind.tls &&
          normalizeBaseUrl(_baseUrl.text).startsWith('https://')) {
        await _trustCertificate();
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    final validation = _validate();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    final profile = _buildProfile();
    final allowed = await _confirmCleartextIfNeeded(profile.baseUrl);
    if (!allowed) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final notifier = ref.read(profilesProvider.notifier);
    final password = _password.text.isEmpty ? null : _password.text;
    final isFirstServer = ref.read(profilesProvider).isEmpty;
    try {
      if (_isNew) {
        await notifier.add(profile, password ?? '');
        final settings = ref.read(settingsProvider);
        if (settings.activeProfileId == null) {
          await ref
              .read(settingsProvider.notifier)
              .setActiveProfile(profile.id);
        }
      } else {
        await notifier.update(profile, password: password);
      }
      if (!mounted) return;
      showMessage(context, 'Server profile saved.');
      if (isFirstServer) {
        // Nothing to go back to yet: open the new server's dashboard.
        context.go('/');
      } else {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is AppError ? error.message : error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pin = _pinnedCertificateSha256;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Add server' : 'Edit server'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          SectionCard(
            title: 'Connection',
            subtitle:
                'AGH Manager talks to the AdGuard Home admin API over /control.',
            children: [
              LabeledTextField(
                label: 'Name',
                controller: _name,
                helperText: 'Only used inside AGH Manager.',
              ),
              LabeledTextField(
                label: 'Address',
                controller: _baseUrl,
                keyboardType: TextInputType.url,
                helperText:
                    'Base URL including scheme and port. A reverse-proxy subpath '
                    'is supported, for example https://dns.example.com/adguard. '
                    'IPv6 addresses need square brackets.',
              ),
              LabeledTextField(
                label: 'Admin user name',
                controller: _username,
                autofillHints: const [AutofillHints.username],
              ),
              LabeledTextField(
                label: _isNew ? 'Admin password' : 'New password (optional)',
                controller: _password,
                obscureText: _obscurePassword,
                autofillHints: const [AutofillHints.password],
                helperText: _isNew
                    ? 'Stored in the platform keychain, never in plain preferences.'
                    : 'Leave empty to keep the stored password.',
                suffix: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (_legacyAllowBadCertificate && pin == null)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: InlineError(
                    message:
                        'This profile used to accept any invalid certificate. '
                        'Trust the server certificate below before connecting over HTTPS.',
                  ),
                ),
              if (pin != null)
                InfoRow(
                  label: 'Trusted certificate',
                  value: formatCertificateFingerprint(pin),
                  monospace: true,
                )
              else
                Text(
                  'HTTPS uses the system trust store. If the server uses a '
                  'self-signed certificate, read it and confirm the fingerprint.',
                  style: theme.textTheme.bodySmall,
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _probingCertificate ? null : _trustCertificate,
                    icon: _probingCertificate
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_user_outlined),
                    label: Text(
                      pin == null
                          ? 'Trust server certificate'
                          : 'Replace trusted certificate',
                    ),
                  ),
                  if (pin != null)
                    TextButton(
                      onPressed: () => setState(() {
                        _pinnedCertificateSha256 = null;
                      }),
                      child: const Text('Forget certificate'),
                    ),
                ],
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: InlineError(message: _error!),
            ),
          if (_testResult != null)
            SectionCard(
              title: 'Connection OK',
              children: [
                InfoRow(label: 'AdGuard Home', value: _testResult!.version),
                InfoRow(
                  label: 'Response time',
                  value: '${_testResult!.responseTime?.inMilliseconds ?? 0} ms',
                ),
                InfoRow(
                  label: 'Protection',
                  value: _testResult!.protectionEnabled
                      ? 'enabled'
                      : 'disabled',
                ),
                InfoRow(
                  label: 'DHCP available',
                  value: _testResult!.dhcpAvailable ? 'yes' : 'no',
                ),
                InfoRow(
                  label: 'Started',
                  value: formatRelative(_testResult!.startTime),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _testing ? null : _test,
                    icon: _testing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi_tethering),
                    label: const Text('Test connection'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Text(
              'Credentials are kept in the iOS keychain or Android encrypted '
              'preferences. They are never written to logs or backups made by '
              'AGH Manager.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
