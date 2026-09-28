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

  testWidgets('app starts on the profiles screen when no server is saved',
      (tester) async {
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
        child: const AghManagerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Server profiles'), findsOneWidget);
    expect(find.text('No servers yet'), findsOneWidget);
  });
}
