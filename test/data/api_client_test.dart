import 'dart:convert';

import 'package:aghmanager/core/errors.dart';
import 'package:aghmanager/core/http_client.dart';
import 'package:aghmanager/data/api/adguard_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/stub_adapter.dart';

Dio _dio(StubAdapter adapter) {
  final dio = createDio(
    baseUrl: 'http://192.168.1.10:3000',
    username: 'admin',
    password: 'secret',
    pinnedCertificateSha256: null,
  );
  dio.httpClientAdapter = adapter;
  return dio;
}

void main() {
  group('normalizeBaseUrl', () {
    test('adds a scheme and removes trailing slashes', () {
      expect(
        normalizeBaseUrl('192.168.1.10:3000/'),
        'http://192.168.1.10:3000',
      );
      expect(
        normalizeBaseUrl('https://dns.example.com/adguard/'),
        'https://dns.example.com/adguard',
      );
    });

    test('strips a trailing /control segment', () {
      expect(normalizeBaseUrl('http://host:3000/control'), 'http://host:3000');
    });

    test('rejects empty input', () {
      expect(normalizeBaseUrl('   '), '');
    });

    test('keeps square brackets around IPv6 hosts', () {
      expect(normalizeBaseUrl('http://[::1]:3000'), 'http://[::1]:3000');
      expect(
        normalizeBaseUrl('https://[2001:db8::10]:443/adguard/'),
        'https://[2001:db8::10]/adguard',
      );
      expect(normalizeBaseUrl('[fd00::1]:3000'), 'http://[fd00::1]:3000');
    });

    test('rejects schemes other than http and https', () {
      expect(normalizeBaseUrl('ftp://192.168.1.10:3000'), '');
      expect(normalizeBaseUrl('file://localhost/tmp'), '');
    });
  });

  group('server address helpers', () {
    test('treats LAN and loopback hosts as local', () {
      expect(isLocalServerHost('192.168.1.10'), isTrue);
      expect(isLocalServerHost('10.0.0.5'), isTrue);
      expect(isLocalServerHost('::1'), isTrue);
      expect(isLocalServerHost('dns.example.com'), isFalse);
    });

    test('flags plain HTTP to a non-local host', () {
      expect(isCleartextNonLocalUrl('http://dns.example.com:3000'), isTrue);
      expect(isCleartextNonLocalUrl('http://192.168.1.10:3000'), isFalse);
      expect(isCleartextNonLocalUrl('https://dns.example.com'), isFalse);
    });
  });

  group('controlPath', () {
    test('prefixes endpoints with /control exactly once', () {
      expect(controlPath('/status'), '/control/status');
      expect(controlPath('/control/status'), '/control/status');
    });
  });

  test('basic auth header is attached to every request', () async {
    final adapter = stubJson(const {});
    final dio = _dio(adapter);

    await AdGuardApi(dio).global.clearCache();

    final request = adapter.lastRequest;
    expect(request.headers['Authorization'], isNotNull);
    expect(
      request.headers['Authorization'],
      'Basic ${base64Credentials('admin', 'secret')}',
    );
    expect(request.path, '/control/cache_clear');
  });

  test('status response is parsed', () async {
    final adapter = stubJson({
      'dns_addresses': ['127.0.0.1'],
      'dns_port': 53,
      'http_port': 3000,
      'protection_enabled': false,
      'protection_disabled_duration': 60000,
      'dhcp_available': true,
      'running': true,
      'version': 'v0.107.55',
      'language': 'en',
      'start_time': 1700000000000,
    });
    final status = await AdGuardApi(_dio(adapter)).global.status();

    expect(status.version, 'v0.107.55');
    expect(status.dnsPort, 53);
    expect(status.protectionEnabled, isFalse);
    expect(status.protectionPaused, isTrue);
    expect(status.dhcpAvailable, isTrue);
    expect(status.startTime, isNotNull);
  });

  group('error mapping', () {
    test('401 becomes an auth error', () async {
      final adapter = stubStatus(401, message: 'invalid credentials');
      await expectLater(
        AdGuardApi(_dio(adapter)).global.status(),
        throwsA(
          isA<AppError>()
              .having((error) => error.kind, 'kind', AppErrorKind.auth)
              .having((error) => error.statusCode, 'status', 401),
        ),
      );
    });

    test('404 becomes unsupported', () async {
      final adapter = stubStatus(404);
      await expectLater(
        AdGuardApi(_dio(adapter)).global.status(),
        throwsA(
          isA<AppError>().having(
            (error) => error.isUnsupported,
            'isUnsupported',
            isTrue,
          ),
        ),
      );
    });

    test('501 becomes unsupported', () async {
      final adapter = stubStatus(501, message: 'not implemented');
      await expectLater(
        AdGuardApi(_dio(adapter)).dhcp.status(),
        throwsA(
          isA<AppError>()
              .having((error) => error.isUnsupported, 'isUnsupported', isTrue)
              .having(
                (error) => error.message,
                'message',
                contains('not implemented'),
              ),
        ),
      );
    });

    test('429 becomes rate limited', () async {
      final adapter = stubStatus(429);
      await expectLater(
        AdGuardApi(_dio(adapter)).filtering.refresh(),
        throwsA(
          isA<AppError>().having(
            (error) => error.kind,
            'kind',
            AppErrorKind.rateLimited,
          ),
        ),
      );
    });

    test('500 becomes a server error', () async {
      final adapter = stubStatus(500, message: 'boom');
      await expectLater(
        AdGuardApi(_dio(adapter)).global.status(),
        throwsA(
          isA<AppError>()
              .having((error) => error.kind, 'kind', AppErrorKind.server)
              .having((error) => error.message, 'message', 'boom'),
        ),
      );
    });

    test('connection errors become offline errors', () async {
      final adapter = stubConnectionError();
      await expectLater(
        AdGuardApi(_dio(adapter)).global.status(),
        throwsA(
          isA<AppError>().having(
            (error) => error.isOffline,
            'isOffline',
            isTrue,
          ),
        ),
      );
    });
  });
}

String base64Credentials(String username, String password) {
  return base64Encode(utf8.encode('$username:$password'));
}
