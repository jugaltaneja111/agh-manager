import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../core/errors.dart';
import '../core/http_client.dart';
import '../core/secure_store.dart';
import '../core/settings.dart';
import '../data/api/adguard_api.dart';
import '../data/models/models.dart';
import '../data/repositories/profile_repository.dart';

final secureStoreProvider = Provider<SecureStore>(
  (ref) => FlutterSecureStore(),
);

final settingsStoreProvider = Provider<SettingsStore>(
  (ref) =>
      throw StateError('settingsStoreProvider must be overridden in main()'),
);

final initialProfilesProvider = Provider<List<ServerProfile>>(
  (ref) => const [],
);

final settingsProvider = StateNotifierProvider<SettingsController, AppSettings>(
  (ref) {
    return SettingsController(ref.watch(settingsStoreProvider));
  },
);

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(
    secureStore: ref.watch(secureStoreProvider),
    preferences: ref.watch(settingsStoreProvider).preferences,
  );
});

class ProfilesController extends StateNotifier<List<ServerProfile>> {
  ProfilesController(
    this._repository,
    List<ServerProfile> initial, {
    required this.onPasswordChanged,
  }) : super(initial);

  final ProfileRepository _repository;
  final VoidCallback onPasswordChanged;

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
      onPasswordChanged();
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
        onPasswordChanged: () =>
            ref.read(connectionEpochProvider.notifier).bump(),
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

/// Rebuilds the HTTP client only when the address, credentials, or TLS pin
/// change. A rename or a connection-test timestamp must not cancel in-flight
/// requests.
final activeConnectionIdentityProvider = Provider<ConnectionIdentity?>((ref) {
  return ref.watch(activeProfileProvider)?.connectionIdentity;
});

class ConnectionEpoch extends StateNotifier<int> {
  ConnectionEpoch() : super(0);

  void bump() => state++;
}

final connectionEpochProvider = StateNotifierProvider<ConnectionEpoch, int>((
  ref,
) {
  return ConnectionEpoch();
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
  ref.watch(connectionEpochProvider);
  final identity = ref.watch(activeConnectionIdentityProvider);
  if (identity == null) return null;
  final profile = ref.read(activeProfileProvider);
  if (profile == null) return null;
  final repository = ref.watch(profileRepositoryProvider);
  final password = await repository.passwordFor(identity.id);
  if (password == null) return null;
  final dio = createDio(
    baseUrl: identity.baseUrl,
    username: identity.username,
    password: password,
    pinnedCertificateSha256: identity.pinnedCertificateSha256,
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
