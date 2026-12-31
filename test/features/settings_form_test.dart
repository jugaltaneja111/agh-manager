import 'package:aghmanager/app/providers.dart';
import 'package:aghmanager/core/http_client.dart';
import 'package:aghmanager/core/secure_store.dart';
import 'package:aghmanager/core/settings.dart';
import 'package:aghmanager/data/api/adguard_api.dart';
import 'package:aghmanager/data/models/models.dart';
import 'package:aghmanager/data/repositories/profile_repository.dart';
import 'package:aghmanager/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/stub_adapter.dart';

const _home = ServerProfile(
  id: 'p1',
  name: 'Home',
  baseUrl: 'http://agh-home.test',
  username: 'admin',
);

const _office = ServerProfile(
  id: 'p2',
  name: 'Office',
  baseUrl: 'http://agh-office.test',
  username: 'admin',
);

Dio _dioFor(String profileName) {
  final adapter = StubAdapter((options) {
    if (options.path == '/control/profile') {
      return jsonBody({'name': profileName, 'language': 'en', 'theme': 'auto'});
    }
    if (options.path == '/control/status') {
      return jsonBody({
        'version': 'v0.107.79',
        'running': true,
        'protection_enabled': true,
        'dns_port': 53,
        'dns_addresses': ['127.0.0.1'],
      });
    }
    if (options.path == '/control/stats') {
      return jsonBody({
        'num_dns_queries': 1,
        'num_blocked_filtering': 0,
        'num_replaced_safebrowsing': 0,
        'num_replaced_parental': 0,
        'avg_processing_time': 0.1,
      });
    }
    if (options.path == '/control/querylog') return jsonBody({'data': []});
    return jsonBody({});
  });
  final dio = createDio(
    baseUrl: 'http://agh.test',
    username: 'admin',
    password: 'secret',
  );
  dio.httpClientAdapter = adapter;
  return dio;
}

void main() {
  testWidgets('admin profile form follows the active server', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'settings.activeProfileId': 'p1'});
    final preferences = await SharedPreferences.getInstance();
    final secureStore = InMemorySecureStore();
    final repository = ProfileRepository(
      secureStore: secureStore,
      preferences: preferences,
    );
    await repository.saveAll([_home, _office]);

    final homeDio = _dioFor('Home Admin');
    final officeDio = _dioFor('Office Admin');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsStoreProvider.overrideWithValue(SettingsStore(preferences)),
          secureStoreProvider.overrideWithValue(secureStore),
          initialProfilesProvider.overrideWithValue(repository.loadAll()),
          activeConnectionProvider.overrideWith((ref) async {
            final profile = ref.watch(activeProfileProvider);
            final dio = profile?.id == 'p2' ? officeDio : homeDio;
            return ActiveConnection(
              profile: profile ?? _home,
              password: 'secret',
              dio: dio,
              api: AdGuardApi(dio),
            );
          }),
        ],
        retry: (retryCount, error) => null,
        child: const AghManagerApp(),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold).first);
    GoRouter.of(context).go('/settings');
    await tester.pumpAndSettle();

    expect(find.text('Home Admin'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Office').last);
    await tester.pumpAndSettle();

    expect(find.text('Office Admin'), findsOneWidget);
    expect(find.text('Home Admin'), findsNothing);
  });
}
