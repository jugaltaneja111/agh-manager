import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';

class TlsScreen extends ConsumerStatefulWidget {
  const TlsScreen({super.key});

  @override
  ConsumerState<TlsScreen> createState() => _TlsScreenState();
}

class _TlsScreenState extends ConsumerState<TlsScreen> {
  final TextEditingController _serverName = TextEditingController();
  final TextEditingController _portHttps = TextEditingController();
  final TextEditingController _portDot = TextEditingController();
  final TextEditingController _portDoq = TextEditingController();
  final TextEditingController _portDnscrypt = TextEditingController();
  final TextEditingController _certificatePath = TextEditingController();
  final TextEditingController _privateKeyPath = TextEditingController();
  final TextEditingController _certificateChain = TextEditingController();
  final TextEditingController _privateKey = TextEditingController();
  final TextEditingController _host = TextEditingController();
  final TextEditingController _clientId = TextEditingController();

  bool _enabled = false;
  bool _forceHttps = false;
  bool _servePlainDns = true;
  bool _initialized = false;
  bool _saving = false;
  bool _validating = false;
  bool _sharing = false;
  String? _error;
  TlsConfig? _base;
  TlsConfig? _validation;

  @override
  void dispose() {
    _serverName.dispose();
    _portHttps.dispose();
    _portDot.dispose();
    _portDoq.dispose();
    _portDnscrypt.dispose();
    _certificatePath.dispose();
    _privateKeyPath.dispose();
    _certificateChain.dispose();
    _privateKey.dispose();
    _host.dispose();
    _clientId.dispose();
    super.dispose();
  }

  void _initFrom(TlsConfig config) {
    _base = config;
    _enabled = config.enabled;
    _forceHttps = config.forceHttps;
    _servePlainDns = config.servePlainDns;
    _serverName.text = config.serverName;
    _portHttps.text = config.portHttps.toString();
    _portDot.text = config.portDnsOverTls.toString();
    _portDoq.text = config.portDnsOverQuic.toString();
    _portDnscrypt.text = config.portDnscrypt.toString();
    _certificatePath.text = config.certificatePath;
    _privateKeyPath.text = config.privateKeyPath;
    _certificateChain.text = config.certificateChain;
    _privateKey.text = '';
    _host.text = config.serverName;
    _initialized = true;
  }

  int _parseInt(TextEditingController controller, int fallback) {
    return int.tryParse(controller.text.trim()) ?? fallback;
  }

  TlsConfig _buildConfig() {
    final base = _base!;
    return base.copyWith(
      enabled: _enabled,
      serverName: _serverName.text.trim(),
      forceHttps: _forceHttps,
      portHttps: _parseInt(_portHttps, base.portHttps),
      portDnsOverTls: _parseInt(_portDot, base.portDnsOverTls),
      portDnsOverQuic: _parseInt(_portDoq, base.portDnsOverQuic),
      portDnscrypt: _parseInt(_portDnscrypt, base.portDnscrypt),
      servePlainDns: _servePlainDns,
      certificatePath: _certificatePath.text.trim(),
      privateKeyPath: _privateKeyPath.text.trim(),
      certificateChain: _certificateChain.text.trim(),
      privateKey: _privateKey.text.trim(),
    );
  }

  Future<void> _toggleEnabled(bool value) async {
    if (value) {
      final confirmed = await confirmAction(
        context,
        title: 'Enable HTTPS?',
        message:
            'Turning on HTTPS can lock clients out until a valid '
            'certificate is configured and the new ports are reachable.',
        confirmLabel: 'Enable',
      );
      if (!confirmed || !mounted) return;
    }
    setState(() => _enabled = value);
  }

  Future<void> _validateConfig() async {
    setState(() {
      _validating = true;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      final result = await connection.api.tls.validate(_buildConfig());
      if (!mounted) return;
      setState(() => _validation = result);
    } on AppError catch (error) {
      if (!mounted) return;
      if (error.isUnsupported) {
        showErrorSnack(context, error);
      } else {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _validating = false);
    }
  }

  Future<void> _save() async {
    final confirmed = await confirmAction(
      context,
      title: 'Save encryption settings',
      message: 'Apply the TLS configuration to the AdGuard Home server?',
      confirmLabel: 'Save',
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      final result = await connection.api.tls.configure(_buildConfig());
      ref.invalidate(tlsStatusProvider);
      if (!mounted) return;
      setState(() {
        _base = result;
        _validation = result;
      });
      showMessage(context, 'Encryption settings saved.');
    } on AppError catch (error) {
      if (!mounted) return;
      if (error.isUnsupported) {
        showErrorSnack(context, error);
      } else {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _downloadProfile(bool dnsOverHttps) async {
    final host = _host.text.trim();
    if (host.isEmpty) {
      setState(
        () =>
            _error = 'Enter the host name the Apple profile should connect to.',
      );
      return;
    }
    // iPad share sheets need an anchor; read it before any await.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    setState(() {
      _sharing = true;
      _error = null;
    });
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      final clientId = _clientId.text.trim();
      final bytes = await connection.api.tls.downloadMobileConfig(
        dnsOverHttps: dnsOverHttps,
        host: host,
        clientId: clientId.isEmpty ? null : clientId,
      );
      final fileName = dnsOverHttps
          ? 'aghmanager-doh.mobileconfig'
          : 'aghmanager-dot.mobileconfig';
      final path = '${Directory.systemTemp.path}/$fileName';
      await File(path).writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path)],
          subject: 'AGH Manager AdGuard Home profile',
          sharePositionOrigin: origin,
        ),
      );
      if (!mounted) return;
      showMessage(context, 'Profile saved to $path');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Widget _validationSection(TlsConfig validation) {
    final dnsNames = validation.dnsNames.isEmpty
        ? 'none'
        : validation.dnsNames.join(', ');
    return SectionCard(
      title: 'Validation result',
      children: [
        InfoRow(
          label: 'Certificate valid',
          value: validation.validCert ? 'yes' : 'no',
        ),
        InfoRow(
          label: 'Chain valid',
          value: validation.validChain ? 'yes' : 'no',
        ),
        InfoRow(label: 'Key valid', value: validation.validKey ? 'yes' : 'no'),
        InfoRow(
          label: 'Certificate and key pair',
          value: validation.validPair ? 'yes' : 'no',
        ),
        InfoRow(label: 'Subject', value: validation.subject),
        InfoRow(label: 'Issuer', value: validation.issuer),
        InfoRow(
          label: 'Not before',
          value: formatDateTime(validation.notBefore),
        ),
        InfoRow(label: 'Not after', value: formatDateTime(validation.notAfter)),
        InfoRow(label: 'DNS names', value: dnsNames),
        InfoRow(label: 'Key type', value: validation.keyType),
        if (validation.warningValidation.isNotEmpty)
          InlineError(message: validation.warningValidation),
      ],
    );
  }

  Widget _buildForm() {
    final validation = _validation;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        SectionCard(
          title: 'Server certificate and ports',
          subtitle:
              'HTTPS, DNS-over-TLS, DNS-over-QUIC and DNSCrypt listeners.',
          children: [
            LabeledSwitch(
              title: 'Enable encryption',
              subtitle:
                  'Requires a valid certificate before clients can connect.',
              value: _enabled,
              onChanged: _toggleEnabled,
            ),
            LabeledTextField(
              label: 'Server name',
              controller: _serverName,
              helperText: 'The host name clients use in their certificates.',
            ),
            LabeledSwitch(
              title: 'Force HTTPS',
              value: _forceHttps,
              onChanged: (value) => setState(() => _forceHttps = value),
            ),
            LabeledTextField(
              label: 'HTTPS port',
              controller: _portHttps,
              keyboardType: TextInputType.number,
            ),
            LabeledTextField(
              label: 'DNS-over-TLS port',
              controller: _portDot,
              keyboardType: TextInputType.number,
            ),
            LabeledTextField(
              label: 'DNS-over-QUIC port',
              controller: _portDoq,
              keyboardType: TextInputType.number,
            ),
            LabeledTextField(
              label: 'DNSCrypt port',
              controller: _portDnscrypt,
              keyboardType: TextInputType.number,
              helperText: 'Set to 0 to disable DNSCrypt.',
            ),
            LabeledSwitch(
              title: 'Serve plain DNS',
              value: _servePlainDns,
              onChanged: (value) => setState(() => _servePlainDns = value),
            ),
            LabeledTextField(
              label: 'Certificate path',
              controller: _certificatePath,
              helperText: 'Path to the certificate on the server.',
            ),
            LabeledTextField(
              label: 'Private key path',
              controller: _privateKeyPath,
              helperText: 'Path to the private key on the server.',
            ),
            LabeledTextField(
              label: 'Certificate chain',
              controller: _certificateChain,
              maxLines: 6,
              monospace: true,
              helperText: 'PEM encoded certificate or chain.',
            ),
            LabeledTextField(
              label: 'Private key',
              controller: _privateKey,
              maxLines: 6,
              monospace: true,
              helperText: 'Leave empty to keep the saved private key.',
            ),
            if (_error != null) InlineError(message: _error!),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _validating ? null : _validateConfig,
                    icon: _validating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_outlined),
                    label: const Text('Validate'),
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
          ],
        ),
        if (validation != null) _validationSection(validation),
        SectionCard(
          title: 'Apple device profiles',
          subtitle: 'Download a configuration profile for iOS and macOS.',
          children: [
            LabeledTextField(
              label: 'Host',
              controller: _host,
              keyboardType: TextInputType.url,
              helperText:
                  'The server must have tls.server_name set, otherwise '
                  'this host is used in the profile.',
            ),
            LabeledTextField(
              label: 'Client ID (optional)',
              controller: _clientId,
              helperText: 'Restrict the profile to a single client.',
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _sharing ? null : () => _downloadProfile(true),
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Download DoH profile'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _sharing ? null : () => _downloadProfile(false),
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Download DoT profile'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Encryption')),
      body: AsyncView<TlsConfig>(
        value: ref.watch(tlsStatusProvider),
        onRetry: () => ref.invalidate(tlsStatusProvider),
        builder: (context, data) {
          if (!_initialized) _initFrom(data);
          return _buildForm();
        },
      ),
    );
  }
}
