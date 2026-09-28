import 'package:aghmanager/core/http_client.dart';
import 'package:aghmanager/data/api/adguard_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/stub_adapter.dart';

Dio _dio(StubAdapter adapter) {
  final dio = createDio(
    baseUrl: 'http://192.168.1.10:3000/subpath',
    username: 'admin',
    password: 'secret',
  );
  dio.httpClientAdapter = adapter;
  return dio;
}

Map<String, Object?> _entry({
  required String domain,
  required String time,
  String client = '192.168.1.20',
  String status = 'NOERROR',
  String reason = 'NotFilteredNotFound',
  String? elapsedMs = '12.5',
}) {
  return {
    'time': time,
    'client': client,
    'status': status,
    'reason': reason,
    'elapsedMs': elapsedMs,
    'question': {'name': domain, 'type': 'A', 'class': 'IN'},
    'answer': [
      {'type': 'A', 'value': '93.184.216.34', 'ttl': 60},
    ],
  };
}

void main() {
  test('query sends older_than, limit and repeated reason parameters',
      () async {
    final adapter = stubJson({
      'oldest': '2024-01-01T00:00:00+03:00',
      'data': [
        _entry(domain: 'example.org', time: '2024-01-02T10:00:00+03:00')
      ],
    });

    await AdGuardApi(_dio(adapter)).queryLog.query(
      olderThan: DateTime.utc(2024, 1, 2, 10),
      limit: 50,
      reasons: const [
        'FilteredBlackList',
        'FilteredSafeBrowsing',
      ],
    );

    final request = adapter.lastRequest;
    expect(request.path, '/control/querylog');
    final query = request.queryParameters;
    expect(query['limit'], 50);
    expect(query['older_than'], isA<String>());
    expect(
      DateTime.parse(query['older_than'] as String).isUtc,
      isTrue,
    );
    expect(query['reason'], ['FilteredBlackList', 'FilteredSafeBrowsing']);
    expect(query.containsKey('offset'), isFalse);
    expect(query.containsKey('search'), isFalse);
  });

  test('blank search is not sent', () async {
    final adapter = stubJson({'oldest': null, 'data': const []});
    await AdGuardApi(_dio(adapter)).queryLog.query(search: '   ', limit: 10);
    expect(adapter.lastRequest.queryParameters.containsKey('search'), isFalse);
  });

  test('search is trimmed when provided', () async {
    final adapter = stubJson({'oldest': null, 'data': const []});
    await AdGuardApi(_dio(adapter))
        .queryLog
        .query(search: '  ads  ', limit: 10);
    expect(adapter.lastRequest.queryParameters['search'], 'ads');
  });

  test('responses are parsed into query log items', () async {
    final adapter = stubJson({
      'oldest': '2024-01-01T00:00:00+03:00',
      'data': [
        _entry(
          domain: 'ads.example.com',
          time: '2024-01-02T10:00:00+03:00',
          reason: 'FilteredBlackList',
          status: 'NXDOMAIN',
        ),
        _entry(
          domain: 'example.org',
          time: '2024-01-02T09:59:00+03:00',
        ),
      ],
    });

    final log = await AdGuardApi(_dio(adapter)).queryLog.query(limit: 100);
    expect(log.data, hasLength(2));
    expect(log.oldest, isNotNull);

    final blocked = log.data.first;
    expect(blocked.domain, 'ads.example.com');
    expect(blocked.isBlocked, isTrue);
    expect(blocked.answer.single.value, '93.184.216.34');
    expect(blocked.elapsedMs, 12.5);
    expect(blocked.dedupeKey, isNotEmpty);

    final allowed = log.data.last;
    expect(allowed.isBlocked, isFalse);
    expect(allowed.isAllowed, isTrue);
  });

  test('reset-style empty payloads are tolerated', () async {
    final adapter = stubJson(const <String, dynamic>{});
    final log = await AdGuardApi(_dio(adapter)).queryLog.query(limit: 10);
    expect(log.data, isEmpty);
    expect(log.oldest, isNull);
  });
}
