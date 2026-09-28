import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../core/errors.dart';
import '../core/http_client.dart';
import '../core/secure_store.dart';
import '../core/settings.dart';
import '../data/api/adguard_api.dart';
import '../data/models/models.dart';
import '../data/repositories/profile_repository.dart';

final secureStoreProvider =
    Provider<SecureStore>((ref) => FlutterSecureStore());

final settingsStoreProvider = Provider<SettingsStore>(
  (ref) =>
      throw StateError('settingsStoreProvider must be overridden in main()'),
);

final initialProfilesProvider = Provider<List<ServerProfile>>(
  (ref) => const [],
);

final settingsProvider =
    StateNotifierProvider<SettingsController, AppSettings>((ref) {
  return SettingsController(ref.watch(settingsStoreProvider));
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(
    secureStore: ref.watch(secureStoreProvider),
    preferences: ref.watch(settingsStoreProvider).preferences,
  );
});

class ProfilesController extends StateNotifier<List<ServerProfile>> {
  ProfilesController(this._repository, List<ServerProfile> initial)
      : super(initial);

  final ProfileRepository _repository;

  Future<void> _persist(List<ServerProfile> profiles) async {
    state = profiles;
    await _repository.saveAll(profiles);
  }

  Future<void> add(ServerProfile profile, String password) async {
    await _repository.savePassword(profile.id, password);
    await _persist([...state, profile]);
  }

  Future<void> update(ServerProfile profile, {String? password}) async {
    if (password != null) {
      await _repository.savePassword(profile.id, password);
    }
    await _persist(
      state
          .map((item) => item.id == profile.id ? profile : item)
          .toList(growable: false),
    );
  }

  Future<void> remove(String id) async {
    await _repository.deletePassword(id);
    await _persist(
      state.where((item) => item.id != id).toList(growable: false),
    );
  }

  Future<void> markConnected(String id, String version) async {
    final now = DateTime.now();
    await _persist(
      state
          .map(
            (item) => item.id == id
                ? item.copyWith(lastConnectedAt: now, lastVersion: version)
                : item,
          )
          .toList(growable: false),
    );
  }

  ServerProfile? byId(String id) {
    for (final profile in state) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  Future<String?> passwordFor(String id) => _repository.passwordFor(id);

  Future<ConnectionCheckResult> test(
    ServerProfile profile, {
    required String password,
  }) {
    return _repository.testConnection(profile, password: password);
  }
}

final profilesProvider =
    StateNotifierProvider<ProfilesController, List<ServerProfile>>((ref) {
  return ProfilesController(
    ref.watch(profileRepositoryProvider),
    ref.watch(initialProfilesProvider),
  );
});

final activeProfileProvider = Provider<ServerProfile?>((ref) {
  final profiles = ref.watch(profilesProvider);
  if (profiles.isEmpty) return null;
  final activeId = ref.watch(settingsProvider).activeProfileId;
  for (final profile in profiles) {
    if (profile.id == activeId) return profile;
  }
  return profiles.first;
});

class ActiveConnection {
  ActiveConnection({
    required this.profile,
    required this.password,
    required this.dio,
    required this.api,
  });

  final ServerProfile profile;
  final String password;
  final Dio dio;
  final AdGuardApi api;
}

final activeConnectionProvider = FutureProvider<ActiveConnection?>((ref) async {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return null;
  final repository = ref.watch(profileRepositoryProvider);
  final password = await repository.passwordFor(profile.id);
  if (password == null) return null;
  final dio = createDio(
    baseUrl: profile.baseUrl,
    username: profile.username,
    password: password,
    allowBadCertificate: profile.allowBadCertificate,
  );
  ref.onDispose(() => dio.close(force: true));
  return ActiveConnection(
    profile: profile,
    password: password,
    dio: dio,
    api: AdGuardApi(dio),
  );
});

FutureProvider<T> serverData<T>(
  FutureOr<T> Function(Ref ref, AdGuardApi api) fetch,
) {
  return FutureProvider<T>((ref) async {
    final connection = await ref.watch(activeConnectionProvider.future);
    if (connection == null) {
      throw AppError.noServerSelected();
    }
    return fetch(ref, connection.api);
  });
}

void invalidateServerData(Ref ref) {
  ref.invalidate(activeConnectionProvider);
}
