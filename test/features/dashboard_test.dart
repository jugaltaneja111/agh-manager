import 'package:aghmanager/app/providers.dart';
import 'package:aghmanager/core/http_client.dart';
import 'package:aghmanager/core/secure_store.dart';
import 'package:aghmanager/core/settings.dart';
import 'package:aghmanager/data/api/adguard_api.dart';
import 'package:aghmanager/data/models/models.dart';
import 'package:aghmanager/data/repositories/profile_repository.dart';
import 'package:aghmanager/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/stub_adapter.dart';

const _profile = ServerProfile(
  id: 'p1',
  name: 'Home',
  baseUrl: 'http://agh.test',
  username: 'admin',
);

Future<StubAdapter> _pumpApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  final secureStore = InMemorySecureStore();
  final repository = ProfileRepository(
    secureStore: secureStore,
    preferences: preferences,
  );
  await repository.saveAll([_profile]);

  final adapter = StubAdapter((options) {
    if (options.path == '/control/stats') {
      return jsonBody({
        'num_dns_queries': 18400,
        'num_blocked_filtering': 4000,
        'num_replaced_safebrowsing': 3,
        'num_replaced_parental': 2,
        'avg_processing_time': 0.27,
      });
    }
    if (options.path == '/control/status') {
      return jsonBody({
        'version': 'v0.107.79',
        'running': true,
        'protection_enabled': true,
        'dns_port': 53,
        'dns_addresses': ['127.0.0.1', '::1', '172.16.8.2'],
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

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(SettingsStore(preferences)),
        secureStoreProvider.overrideWithValue(secureStore),
        initialProfilesProvider.overrideWithValue(repository.loadAll()),
        activeConnectionProvider.overrideWith(
          (ref) async => ActiveConnection(
            profile: _profile,
            password: 'secret',
            dio: dio,
            api: AdGuardApi(dio),
          ),
        ),
      ],
      retry: (retryCount, error) => null,
      child: const AghManagerApp(),
    ),
  );
  await tester.pumpAndSettle();
  return adapter;
}

void main() {
  // Roughly the user's Android phone: 360 logical pixels wide, and a
  // larger-than-default display size.
  void phoneScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets('stat tiles sit two per row on a narrow phone', (tester) async {
    phoneScreen(tester);
    await _pumpApp(tester);

    final queries = tester.getTopLeft(find.text('DNS queries'));
    final blocked = tester.getTopLeft(find.text('Blocked'));
    expect(blocked.dy, queries.dy, reason: 'Blocked shares the first row');
    expect(blocked.dx, greaterThan(queries.dx));
  });

  testWidgets('statistics start on the first screen, server details follow', (
    tester,
  ) async {
    phoneScreen(tester);
    await _pumpApp(tester);

    expect(find.text('Protection'), findsOneWidget);
    expect(find.text('Enabled'), findsOneWidget);
    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(
      tester.getBottomLeft(find.text('DNS queries')).dy,
      lessThan(screenHeight),
    );

    await tester.scrollUntilVisible(
      find.text('DNS port'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('AdGuard Home v0.107.79'), findsOneWidget);
  });

  testWidgets('tapping Blocked opens the query log filtered to blocks', (
    tester,
  ) async {
    phoneScreen(tester);
    final adapter = await _pumpApp(tester);

    await tester.tap(find.text('Blocked'));
    await tester.pumpAndSettle();

    expect(find.text('Query log'), findsWidgets);
    final request = adapter.requests.lastWhere(
      (options) => options.path == '/control/querylog',
    );
    expect(request.queryParameters['reason'], FilteringReasons.blockedReasons);
  });

  testWidgets(
    'floating tab bar switches tabs and stays clear of the add button',
    (tester) async {
      phoneScreen(tester);
      await _pumpApp(tester);

      await tester.tap(find.text('Clients'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(FloatingActionButton)).dy,
        lessThan(tester.getTopLeft(find.text('More')).dy - 8),
        reason: 'the add button sits above the tab bar',
      );
      expect(tester.takeException(), isNull);
    },
  );

  // Every screen reachable from the tab bar and the More list must lay out
  // on a narrow phone with a larger display size, without overflowing.
  for (final route in [
    '/querylog',
    '/filtering',
    '/clients',
    '/more',
    '/dashboard/dns',
    '/stats/settings',
    '/querylog/settings',
    '/rewrites',
    '/security',
    '/dhcp',
    '/tls',
    '/health',
    '/settings',
    '/about',
    '/profiles',
  ]) {
    testWidgets('$route lays out on a narrow phone', (tester) async {
      phoneScreen(tester);
      await _pumpApp(tester);
      final context = tester.element(find.byType(Scaffold).first);
      GoRouter.of(context).go(route);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
