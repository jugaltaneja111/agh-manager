import 'package:aghmanager/app/providers.dart';
import 'package:aghmanager/core/secure_store.dart';
import 'package:aghmanager/core/settings.dart';
import 'package:aghmanager/data/models/models.dart';
import 'package:aghmanager/data/repositories/profile_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('renaming a profile does not rebuild the active connection', () async {
    SharedPreferences.setMockInitialValues({'settings.activeProfileId': 'p1'});
    final preferences = await SharedPreferences.getInstance();
    final secureStore = InMemorySecureStore();
    final repository = ProfileRepository(
      secureStore: secureStore,
      preferences: preferences,
    );
    const profile = ServerProfile(
      id: 'p1',
      name: 'Home',
      baseUrl: 'http://agh.test',
      username: 'admin',
    );
    await repository.saveAll([profile]);
    await repository.savePassword('p1', 'secret');

    final container = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(SettingsStore(preferences)),
        secureStoreProvider.overrideWithValue(secureStore),
        initialProfilesProvider.overrideWithValue(repository.loadAll()),
      ],
      retry: (retryCount, error) => null,
    );
    addTearDown(container.dispose);

    final first = await container.read(activeConnectionProvider.future);
    expect(first, isNotNull);

    await container
        .read(profilesProvider.notifier)
        .update(profile.copyWith(name: 'Renamed'));
    final afterRename = await container.read(activeConnectionProvider.future);
    expect(identical(first!.dio, afterRename!.dio), isTrue);

    await container
        .read(profilesProvider.notifier)
        .markConnected('p1', 'v0.107.79');
    final afterTest = await container.read(activeConnectionProvider.future);
    expect(identical(first.dio, afterTest!.dio), isTrue);

    await container
        .read(profilesProvider.notifier)
        .update(profile.copyWith(baseUrl: 'http://agh-two.test'));
    final afterAddress = await container.read(activeConnectionProvider.future);
    expect(identical(first.dio, afterAddress!.dio), isFalse);
  });
}
