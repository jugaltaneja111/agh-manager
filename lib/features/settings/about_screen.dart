import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/form_fields.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  Future<void> _launch(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    if (!context.mounted) return;
    showMessage(context, 'Could not open $url');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          SectionCard(
            title: kAppName,
            subtitle: 'Version $kAppVersion',
            children: [
              InfoRow(label: 'Application id', value: kApplicationId),
              const SizedBox(height: 8),
              Text(
                'A Flutter client to monitor and administer a remote AdGuard Home server.',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.code),
                  title: const Text('AdGuard Home project'),
                  subtitle: const Text(kProjectUrl),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => _launch(context, kProjectUrl),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('API documentation'),
                  subtitle: const Text(kApiDocsUrl),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => _launch(context, kApiDocsUrl),
                ),
              ],
            ),
          ),
          const SectionCard(
            title: 'iOS installation limits',
            children: [
              _Bullet(
                'Free Apple ID builds expire after about 7 days and must be '
                're-signed with Sideloadly.',
              ),
              _Bullet('At most 3 sideloaded apps can be installed at a time.'),
              _Bullet(
                'Push notifications, Network Extension and App Groups are not '
                'available with a free account.',
              ),
              _Bullet('An unsigned IPA cannot be installed on stock iOS.'),
              _Bullet('iOS Developer Mode must be enabled.'),
            ],
          ),
          const SectionCard(
            title: 'API target',
            children: [
              _Bullet('AGH Manager targets AdGuard Home 0.107.x.'),
              _Bullet(
                'Missing endpoints (HTTP 404) disable the related controls.',
              ),
              _Bullet(
                'DHCP endpoints return HTTP 501 on platforms where the '
                'built-in DHCP server is unavailable.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6, right: 8),
            child: Icon(Icons.circle, size: 6),
          ),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
