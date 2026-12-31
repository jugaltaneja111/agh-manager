import 'package:flutter/material.dart';
import 'package:aghmanager/core/settings.dart';
import 'package:aghmanager/core/secure_store.dart';
import 'package:aghmanager/data/repositories/profile_repository.dart';
import 'package:aghmanager/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aghmanager/app/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app starts on the profiles screen when no server is saved', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final secureStore = InMemorySecureStore();
    final repository = ProfileRepository(
      secureStore: secureStore,
      preferences: preferences,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsStoreProvider.overrideWithValue(SettingsStore(preferences)),
          secureStoreProvider.overrideWithValue(secureStore),
          initialProfilesProvider.overrideWithValue(repository.loadAll()),
        ],
        retry: (retryCount, error) => null,
        child: const AghManagerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Server profiles'), findsOneWidget);
    expect(find.text('No servers yet'), findsOneWidget);
  });

  testWidgets('add server opens the profile form when no server is saved', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final secureStore = InMemorySecureStore();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsStoreProvider.overrideWithValue(SettingsStore(preferences)),
          secureStoreProvider.overrideWithValue(secureStore),
        ],
        retry: (retryCount, error) => null,
        child: const AghManagerApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();

    expect(find.text('No servers yet'), findsNothing);
    expect(find.text('Add server'), findsOneWidget);

    // Fill the form in order: name, address, user name, password.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Home');
    await tester.enterText(fields.at(1), '192.168.1.10:3000');
    await tester.enterText(fields.at(2), 'admin');
    await tester.enterText(fields.at(3), 'secret');
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Saved and moved on to the dashboard, with the password in secure storage.
    expect(find.text('Add server'), findsNothing);
    expect(find.text('Server profiles'), findsNothing);
    final repository = ProfileRepository(
      secureStore: secureStore,
      preferences: preferences,
    );
    final saved = repository.loadAll().single;
    expect(saved.name, 'Home');
    expect(saved.baseUrl, 'http://192.168.1.10:3000');
    expect(await repository.passwordFor(saved.id), 'secret');
  });
}
