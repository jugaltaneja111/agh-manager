import 'package:aghmanager/app/providers.dart';
import 'package:aghmanager/core/http_client.dart';
import 'package:aghmanager/core/settings.dart';
import 'package:aghmanager/data/api/adguard_api.dart';
import 'package:aghmanager/data/models/models.dart';
import 'package:aghmanager/features/querylog/querylog_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/stub_adapter.dart';

final _base = DateTime.utc(2026, 1, 1, 12);

Map<String, Object?> _entry(int second) {
  return {
    'time': _base.add(Duration(seconds: second)).toIso8601String(),
    'client': '192.168.1.20',
    'status': 'NOERROR',
    'reason': 'NotFilteredNotFound',
    'elapsedMs': '1.0',
    'question': {'name': 'host$second.example', 'type': 'A', 'class': 'IN'},
  };
}

Future<ProviderContainer> _container(StubAdapter adapter) async {
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  final dio = createDio(
    baseUrl: 'http://agh.test',
    username: 'admin',
    password: 'secret',
  );
  dio.httpClientAdapter = adapter;
  final container = ProviderContainer(
    overrides: [
      settingsStoreProvider.overrideWithValue(SettingsStore(preferences)),
      activeConnectionProvider.overrideWith(
        (ref) async => ActiveConnection(
          profile: const ServerProfile(
            id: 'p1',
            name: 'Test',
            baseUrl: 'http://agh.test',
          ),
          password: 'secret',
          dio: dio,
          api: AdGuardApi(dio),
        ),
      ),
    ],
    retry: (retryCount, error) => null,
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('clearFilter stops live polling', () async {
    final adapter = StubAdapter((options) => jsonBody({'data': <Object>[]}));
    final container = await _container(adapter);
    final controller = container.read(queryLogControllerProvider.notifier);

    controller.startLive(const Duration(milliseconds: 10));
    await controller.clearFilter();
    final afterClear = adapter.requests.length;
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(container.read(queryLogControllerProvider).live, isFalse);
    expect(adapter.requests.length, afterClear);
  });

  test('live poll pages back until it overlaps the loaded entries', () async {
    // Initial load: one known entry. First poll page: a full page of 100 new
    // entries. Second poll page: one more new entry plus the known one.
    final fullPage = [for (var s = 300; s > 200; s--) _entry(s)];
    final responses = <Map<String, Object?>>[
      {
        'data': [_entry(100)],
      },
      {'data': fullPage},
      {
        'data': [_entry(150), _entry(100)],
      },
    ];
    final adapter = StubAdapter(
      (options) => jsonBody(
        responses.isEmpty ? {'data': <Object>[]} : responses.removeAt(0),
      ),
    );
    final container = await _container(adapter);
    final controller = container.read(queryLogControllerProvider.notifier);

    await controller.load();
    controller.startLive(const Duration(milliseconds: 20));
    // Later polls get empty pages, so waiting longer cannot change the result.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.stopLive();

    final items = container.read(queryLogControllerProvider).items;
    expect(items, hasLength(102));
    expect(items.first.domain, 'host300.example');
    expect(items[100].domain, 'host150.example');
    expect(items.last.domain, 'host100.example');
    expect(
      adapter.requests[2].queryParameters['older_than'],
      _base.add(const Duration(seconds: 201)).toIso8601String(),
    );
  });

  test('a late older load does not replace a newer load', () async {
    var started = 0;
    late final StubAdapter adapter;
    adapter = StubAdapter(
      (options) {
        final index = adapter.requests.length;
        if (index == 1) {
          return jsonBody({
            'data': [_entry(1)],
          });
        }
        return jsonBody({
          'data': [_entry(2)],
        });
      },
      delay: (options) async {
        started++;
        if (started == 1) {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        }
      },
    );
    final container = await _container(adapter);
    final controller = container.read(queryLogControllerProvider.notifier);

    final first = controller.load();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final second = controller.load();
    await Future.wait([first, second]);

    final items = container.read(queryLogControllerProvider).items;
    expect(items, hasLength(1));
    expect(items.single.domain, 'host2.example');
  });

  test('a late loadMore does not mix into a newer load', () async {
    var loads = 0;
    late final StubAdapter adapter;
    adapter = StubAdapter(
      (options) {
        if (options.queryParameters['older_than'] != null) {
          return jsonBody({
            'data': [_entry(10)],
          });
        }
        loads++;
        if (loads == 1) {
          return jsonBody({
            'data': [_entry(50)],
          });
        }
        return jsonBody({
          'data': [_entry(80)],
        });
      },
      delay: (options) async {
        if (options.queryParameters['older_than'] != null) {
          await Future<void>.delayed(const Duration(milliseconds: 80));
        }
      },
    );
    final container = await _container(adapter);
    final controller = container.read(queryLogControllerProvider.notifier);

    await controller.load();
    final more = controller.loadMore();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await controller.load();
    await more;

    final items = container.read(queryLogControllerProvider).items;
    expect(items.map((item) => item.domain), ['host80.example']);
  });

  test('resetForServerChange drops the previous server entries', () async {
    final adapter = StubAdapter(
      (options) => jsonBody({
        'data': [_entry(1)],
      }),
    );
    final container = await _container(adapter);
    final controller = container.read(queryLogControllerProvider.notifier);

    await controller.load();
    expect(container.read(queryLogControllerProvider).items, isNotEmpty);
    controller.resetForServerChange();
    expect(container.read(queryLogControllerProvider).items, isEmpty);
  });

  test('stops loading older entries at the 2,000-entry cap', () async {
    var nextSecond = 5000;
    final adapter = StubAdapter((options) {
      final data = [for (var i = 0; i < 100; i++) _entry(nextSecond - i)];
      nextSecond -= 100;
      return jsonBody({'data': data});
    });
    final container = await _container(adapter);
    final controller = container.read(queryLogControllerProvider.notifier);

    await controller.load();
    while (container.read(queryLogControllerProvider).hasMore) {
      await controller.loadMore();
    }

    final state = container.read(queryLogControllerProvider);
    expect(state.items, hasLength(2000));
    expect(state.atCap, isTrue);
    expect(state.hasMore, isFalse);
    final requests = adapter.requests.length;
    await controller.loadMore();
    expect(adapter.requests.length, requests);
  });

  test('a transient poll error keeps live mode and retries', () async {
    var calls = 0;
    final adapter = StubAdapter((options) {
      calls++;
      if (calls == 1) {
        return jsonBody({
          'data': [_entry(1)],
        });
      }
      if (calls == 2) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'stub offline',
        );
      }
      return jsonBody({
        'data': [_entry(2), _entry(1)],
      });
    });
    final container = await _container(adapter);
    final controller = container.read(queryLogControllerProvider.notifier);

    await controller.load();
    controller.startLive(const Duration(milliseconds: 20));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    controller.stopLive();

    final state = container.read(queryLogControllerProvider);
    expect(state.items.first.domain, 'host2.example');
  });
}
