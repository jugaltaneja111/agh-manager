import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/providers.dart';
import 'app/router.dart';
import 'app/theme.dart';
import 'core/secure_store.dart';
import 'core/settings.dart';
import 'data/repositories/profile_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Release builds replace a failed build with a blank grey ErrorWidget.
  // Show the exception text so a crash on device can be read and reported.
  ErrorWidget.builder = (details) {
    return Material(
      color: const Color(0xFFF7F4EF),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Text(
              'Something went wrong.\n\n${details.exceptionAsString()}',
              style: const TextStyle(color: Color(0xFF1C1B1F), fontSize: 16),
            ),
          ),
        ),
      ),
    );
  };

  final preferences = await SharedPreferences.getInstance();
  final secureStore = FlutterSecureStore();
  final repository = ProfileRepository(
    secureStore: secureStore,
    preferences: preferences,
  );
  final profiles = repository.loadAll();

  runApp(
    ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(SettingsStore(preferences)),
        secureStoreProvider.overrideWithValue(secureStore),
        initialProfilesProvider.overrideWithValue(profiles),
      ],
      // Riverpod 3 retries failed providers by default. A wrong password or an
      // offline server should surface immediately, and every screen already
      // offers pull-to-refresh and a retry button.
      retry: (retryCount, error) => null,
      child: const AghManagerApp(),
    ),
  );
}

class AghManagerApp extends ConsumerWidget {
  const AghManagerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'AGH Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.theme.themeMode,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en')],
    );
  }
}
