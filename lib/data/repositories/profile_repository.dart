import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/http_client.dart';
import '../../core/secure_store.dart';
import '../api/adguard_api.dart';
import '../models/models.dart';

class ProfileRepository {
  ProfileRepository({
    required SecureStore secureStore,
    required SharedPreferences preferences,
  })  : _secureStore = secureStore,
        _preferences = preferences;

  final SecureStore _secureStore;
  final SharedPreferences _preferences;

  static const String _profilesKey = 'profiles.v1';

  static String _passwordKey(String id) => 'profile.password.$id';

  List<ServerProfile> loadAll() {
    final raw = _preferences.getString(_profilesKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      return asList(decoded)
          .map((element) => ServerProfile.fromJson(asMap(element)))
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveAll(List<ServerProfile> profiles) async {
    final encoded = jsonEncode(
      profiles.map((profile) => profile.toJson()).toList(growable: false),
    );
    await _preferences.setString(_profilesKey, encoded);
  }

  Future<String?> passwordFor(String id) => _secureStore.read(_passwordKey(id));

  Future<void> savePassword(String id, String password) =>
      _secureStore.write(_passwordKey(id), password);

  Future<void> deletePassword(String id) =>
      _secureStore.delete(_passwordKey(id));

  Future<ConnectionCheckResult> testConnection(
    ServerProfile profile, {
    required String password,
    Duration connectTimeout = const Duration(seconds: 5),
  }) async {
    final stopwatch = Stopwatch()..start();
    final dio = createDio(
      baseUrl: profile.baseUrl,
      username: profile.username,
      password: password,
      allowBadCertificate: profile.allowBadCertificate,
      connectTimeout: connectTimeout,
      receiveTimeout: const Duration(seconds: 15),
    );
    try {
      final status = await AdGuardApi(dio).global.status();
      stopwatch.stop();
      return ConnectionCheckResult(
        version: status.version,
        protectionEnabled: status.protectionEnabled,
        running: status.running,
        dhcpAvailable: status.dhcpAvailable,
        startTime: status.startTime,
        responseTime: stopwatch.elapsed,
      );
    } finally {
      dio.close(force: true);
    }
  }
}
