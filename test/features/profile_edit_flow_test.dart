import 'package:aghmanager/app/providers.dart';
import 'package:aghmanager/app/route_extra.dart';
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
  name: 'home-vps',
  baseUrl: 'https://dns.jtlab.in',
  username: 'jugaltaneja',
);

Future<ProviderContainer> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({'settings.activeProfileId': 'p1'});
  final preferences = await SharedPreferences.getInstance();
  final secureStore = InMemorySecureStore();
  final repository = ProfileRepository(
    secureStore: secureStore,
    preferences: preferences,
  );
  await repository.saveAll([_profile]);
  await repository.savePassword('p1', 'secret');

  final adapter = StubAdapter((options) {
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
    return jsonBody({});
  });
  final dio = createDio(
    baseUrl: _profile.baseUrl,
    username: _profile.username,
    password: 'secret',
  );
  dio.httpClientAdapter = adapter;

  final container = ProviderContainer(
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
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const AghManagerApp(),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _openProfiles(WidgetTester tester) async {
  await tester.tap(find.text('More'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('home-vps'));
  await tester.pumpAndSettle();
  expect(find.text('Server profiles'), findsOneWidget);
}

void main() {
  test(
    'route extra accepts a profile object and the JSON map go_router restores',
    () {
      expect(serverProfileFromExtra(_profile)?.name, 'home-vps');
      expect(
        serverProfileFromExtra(_profile.toJson())?.baseUrl,
        _profile.baseUrl,
      );
      expect(serverProfileFromExtra(null), isNull);
    },
  );

  testWidgets(
    'editing a server survives the router refresh that follows a profile update',
    (tester) async {
      await _pumpApp(tester);
      await _openProfiles(tester);

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Edit server'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // go_router stores route state by JSON-encoding extra. A refresh decodes
      // that JSON as a Map, and the editor used to crash when it cast the map
      // back to ServerProfile.
      final context = tester.element(find.byType(Scaffold).first);
      GoRouter.of(context).refresh();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Edit server'), findsOneWidget);
      expect(find.text('dns.jtlab.in'), findsNothing);
      expect(find.text('https://dns.jtlab.in'), findsOneWidget);
    },
  );

  testWidgets('add server opens the editor', (tester) async {
    await _pumpApp(tester);
    await _openProfiles(tester);

    await tester.tap(find.byTooltip('Add server'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Add server'), findsWidgets);
    expect(find.text('Trust server certificate'), findsOneWidget);
  });

  testWidgets('test connection reports a failure without crashing the editor', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _openProfiles(tester);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Test connection'));
    await tester.tap(find.text('Test connection'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Edit server'), findsOneWidget);
  });

  testWidgets('saving an edited server returns to the profile list', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _openProfiles(tester);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'home-vps-renamed');
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Edit server'), findsNothing);
    expect(find.text('Server profiles'), findsOneWidget);
    expect(find.text('home-vps-renamed'), findsOneWidget);
  });

  testWidgets('a restored profile map still opens the editor', (tester) async {
    await _pumpApp(tester);
    final context = tester.element(find.byType(Scaffold).first);
    GoRouter.of(context).push('/profiles/edit', extra: _profile.toJson());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Edit server'), findsOneWidget);
  });
}
