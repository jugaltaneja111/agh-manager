// Runs the real API layer against a disposable AdGuard Home.
//
//   docker compose up -d
//   AGH_TEST_URL=http://localhost:3300 flutter test test/integration
//
// Skipped unless AGH_TEST_URL is set. It writes settings, so never point it at
// a production server.
//
// Settings round trips read the raw JSON, parse it into the app's model, write
// the model back exactly as the settings screens do, and check the server's
// JSON is unchanged. That catches fields the models drop or rename.
@TestOn('vm')
library;

import 'dart:io';

import 'package:aghmanager/core/errors.dart';
import 'package:aghmanager/core/http_client.dart';
import 'package:aghmanager/data/api/adguard_api.dart';
import 'package:aghmanager/data/models/models.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

final String? _url = Platform.environment['AGH_TEST_URL'];
final String _user = Platform.environment['AGH_TEST_USER'] ?? 'admin';
final String _password =
    Platform.environment['AGH_TEST_PASSWORD'] ?? 'testpass123';

void main() {
  final skip = _url == null ? 'AGH_TEST_URL is not set' : false;
  late Dio dio;
  late AdGuardApi api;

  setUpAll(() {
    if (_url == null) return;
    dio = createDio(
      baseUrl: normalizeBaseUrl(_url!),
      username: _user,
      password: _password,
    );
    api = AdGuardApi(dio);
  });

  Future<Object?> raw(String path) async => (await dio.get(path)).data;

  Future<void> expectRoundTrip(
    String path,
    Future<void> Function(Map<String, dynamic> json) writeBack,
  ) async {
    final before = await raw(path) as Map<String, dynamic>;
    await writeBack(before);
    final after = await raw(path);
    // null and [] mean the same to AdGuard Home (e.g. allowed_clients).
    expect(
      _normalise(after),
      _normalise(before),
      reason: 'writing back $path changed the server',
    );
  }

  group('live AdGuard Home', skip: skip, () {
    test('wrong password maps to an auth error', () async {
      final bad = AdGuardApi(
        createDio(
          baseUrl: normalizeBaseUrl(_url!),
          username: _user,
          password: 'wrong-password',
        ),
      );
      await expectLater(
        bad.global.status(),
        throwsA(
          isA<AppError>().having((e) => e.kind, 'kind', AppErrorKind.auth),
        ),
      );
    });

    test('read endpoints parse', () async {
      final status = await api.global.status();
      expect(status.version, startsWith('v0.107.'));
      expect(status.running, isTrue);
      await api.stats.stats();
      await api.stats.stats(recent: const Duration(hours: 24));
      await api.queryLog.query(limit: 10);
      await api.filtering.status();
      await api.clients.list();
      await api.rewrite.list();
      await api.security.safeBrowsingStatus();
      await api.security.parentalStatus();
      await api.security.blockedServicesAll();
      await api.dhcp.status();
      await api.dhcp.interfaces();
      await api.tls.status();
      final profile = await api.profile.info();
      expect(profile.name, _user);
    });

    test('protection can be paused and resumed', () async {
      await api.global.setProtection(
        const SetProtectionRequest(enabled: false, duration: 60000),
      );
      final paused = await api.global.status();
      expect(paused.protectionEnabled, isFalse);
      await api.global.setProtection(const SetProtectionRequest(enabled: true));
      expect((await api.global.status()).protectionEnabled, isTrue);
    });

    test('cache clear endpoint exists', () async {
      await api.global.clearCache();
    });

    test('custom rules and check host', () async {
      // AdGuard Home rebuilds its filtering engine asynchronously after
      // set_rules, so poll briefly for the new verdict.
      Future<String> reasonEventually(bool Function(String) done) async {
        var reason = '';
        for (var i = 0; i < 25; i++) {
          reason = (await api.filtering.checkHost(
            name: 'blocked-by-agh-manager.test',
          )).reason;
          if (done(reason)) break;
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
        return reason;
      }

      await api.filtering.setRules(['||blocked-by-agh-manager.test^']);
      expect(
        await reasonEventually((r) => r == 'FilteredBlackList'),
        'FilteredBlackList',
      );
      await api.filtering.setRules([]);
      expect(
        await reasonEventually((r) => r != 'FilteredBlackList'),
        isNot('FilteredBlackList'),
      );
    });

    test('rewrites add, update and delete', () async {
      const entry = RewriteEntry(
        domain: 'nas.agh-test.lan',
        answer: '10.0.0.5',
      );
      await api.rewrite.add(entry);
      expect(await api.rewrite.list(), contains(_rewriteMatcher(entry)));
      const updated = RewriteEntry(
        domain: 'nas.agh-test.lan',
        answer: '10.0.0.6',
      );
      await api.rewrite.update(
        const RewriteUpdateRequest(target: entry, update: updated),
      );
      expect(await api.rewrite.list(), contains(_rewriteMatcher(updated)));
      await api.rewrite.delete(updated);
      expect(
        await api.rewrite.list(),
        isNot(contains(_rewriteMatcher(updated))),
      );
    });

    test('clients add, update and delete', () async {
      const client = Client(name: 'agh-manager-test', ids: ['10.9.9.9']);
      await api.clients.add(client);
      final listed = await api.clients.list();
      final saved = listed.clients.firstWhere(
        (c) => c.name == 'agh-manager-test',
      );
      expect(saved.ids, ['10.9.9.9']);
      await api.clients.update(
        ClientUpdateRequest(
          name: 'agh-manager-test',
          data: Client(
            name: 'agh-manager-test',
            ids: const ['10.9.9.10'],
            useGlobalSettings: saved.useGlobalSettings,
          ),
        ),
      );
      final after = await api.clients.list();
      expect(
        after.clients.firstWhere((c) => c.name == 'agh-manager-test').ids,
        ['10.9.9.10'],
      );
      await api.clients.delete('agh-manager-test');
    });

    test('bodyless actions are accepted', () async {
      await api.security.setSafeBrowsingEnabled(true);
      expect((await api.security.safeBrowsingStatus()).enabled, isTrue);
      await api.security.setSafeBrowsingEnabled(false);
      expect((await api.security.safeBrowsingStatus()).enabled, isFalse);
      await api.queryLog.clear();
      await api.stats.reset();
      await api.dhcp.resetLeases();
    });

    test('parental control can be toggled', () async {
      await api.security.setParentalEnabled(true);
      expect((await api.security.parentalStatus()).enabled, isTrue);
      await api.security.setParentalEnabled(false);
      expect((await api.security.parentalStatus()).enabled, isFalse);
    });

    group('settings round trips', () {
      test('DNS settings', () async {
        await expectRoundTrip(
          '/control/dns_info',
          (json) => api.global.setDnsConfig(DnsConfig.fromJson(json)),
        );
      });

      test('statistics settings', () async {
        await expectRoundTrip(
          '/control/stats/config',
          (json) => api.stats.updateConfig(StatsSettings.fromJson(json)),
        );
      });

      test('query log settings', () async {
        await expectRoundTrip(
          '/control/querylog/config',
          (json) => api.queryLog.updateConfig(QueryLogSettings.fromJson(json)),
        );
      });

      test('safe search', () async {
        await expectRoundTrip(
          '/control/safesearch/status',
          (json) =>
              api.security.updateSafeSearch(SafeSearchConfig.fromJson(json)),
        );
      });

      test('blocked services schedule', () async {
        await expectRoundTrip(
          '/control/blocked_services/get',
          (json) => api.security.updateBlockedServices(
            BlockedServicesSchedule.fromJson(json),
          ),
        );
      });

      test('access list', () async {
        await expectRoundTrip(
          '/control/access/list',
          (json) => api.clients.setAccess(AccessList.fromJson(json)),
        );
      });

      test('rewrite settings', () async {
        await expectRoundTrip(
          '/control/rewrite/settings',
          (json) => api.rewrite.updateSettings(RewriteSettings.fromJson(json)),
        );
      });
    });
  });
}

Object? _normalise(Object? value) => switch (value) {
  null => const <Object?>[],
  Map() => {for (final e in value.entries) e.key: _normalise(e.value)},
  List() => [for (final e in value) _normalise(e)],
  _ => value,
};

Matcher _rewriteMatcher(RewriteEntry entry) => isA<RewriteEntry>()
    .having((e) => e.domain, 'domain', entry.domain)
    .having((e) => e.answer, 'answer', entry.answer);
