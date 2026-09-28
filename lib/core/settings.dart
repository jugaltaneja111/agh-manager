import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeSetting { system, light, dark }

extension AppThemeSettingX on AppThemeSetting {
  ThemeMode get themeMode => switch (this) {
        AppThemeSetting.system => ThemeMode.system,
        AppThemeSetting.light => ThemeMode.light,
        AppThemeSetting.dark => ThemeMode.dark,
      };

  String get label => switch (this) {
        AppThemeSetting.system => 'System',
        AppThemeSetting.light => 'Light',
        AppThemeSetting.dark => 'Dark',
      };
}

const List<Duration> kDashboardRefreshOptions = [
  Duration(seconds: 10),
  Duration(seconds: 30),
  Duration(minutes: 1),
  Duration(minutes: 5),
  Duration(minutes: 15),
  Duration.zero,
];

const List<Duration> kQueryLogPollOptions = [
  Duration(seconds: 2),
  Duration(seconds: 5),
  Duration(seconds: 10),
  Duration(seconds: 30),
  Duration.zero,
];

String describeInterval(Duration duration) {
  if (duration == Duration.zero) return 'Off';
  if (duration.inSeconds < 60) return '${duration.inSeconds}s';
  return '${duration.inMinutes}m';
}

class AppSettings {
  const AppSettings({
    this.theme = AppThemeSetting.system,
    this.dashboardRefresh = const Duration(seconds: 30),
    this.queryLogPoll = const Duration(seconds: 2),
    this.activeProfileId,
    this.queryLogLimit = 100,
    this.dashboardHours = 24,
  });

  final AppThemeSetting theme;
  final Duration dashboardRefresh;
  final Duration queryLogPoll;
  final String? activeProfileId;
  final int queryLogLimit;
  final int dashboardHours;

  AppSettings copyWith({
    AppThemeSetting? theme,
    Duration? dashboardRefresh,
    Duration? queryLogPoll,
    String? activeProfileId,
    bool clearActiveProfile = false,
    int? queryLogLimit,
    int? dashboardHours,
  }) {
    return AppSettings(
      theme: theme ?? this.theme,
      dashboardRefresh: dashboardRefresh ?? this.dashboardRefresh,
      queryLogPoll: queryLogPoll ?? this.queryLogPoll,
      activeProfileId:
          clearActiveProfile ? null : (activeProfileId ?? this.activeProfileId),
      queryLogLimit: queryLogLimit ?? this.queryLogLimit,
      dashboardHours: dashboardHours ?? this.dashboardHours,
    );
  }
}

class SettingsStore {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;

  SharedPreferences get preferences => _prefs;

  static const _themeKey = 'settings.theme';
  static const _dashboardRefreshKey = 'settings.dashboardRefreshSeconds';
  static const _queryLogPollKey = 'settings.queryLogPollSeconds';
  static const _activeProfileKey = 'settings.activeProfileId';
  static const _queryLogLimitKey = 'settings.queryLogLimit';
  static const _dashboardHoursKey = 'settings.dashboardHours';

  AppSettings load() {
    return AppSettings(
      theme: AppThemeSetting.values.firstWhere(
        (value) => value.name == _prefs.getString(_themeKey),
        orElse: () => AppThemeSetting.system,
      ),
      dashboardRefresh: Duration(
        seconds: _prefs.getInt(_dashboardRefreshKey) ?? 30,
      ),
      queryLogPoll: Duration(
        seconds: _prefs.getInt(_queryLogPollKey) ?? 2,
      ),
      activeProfileId: _prefs.getString(_activeProfileKey),
      queryLogLimit: _prefs.getInt(_queryLogLimitKey) ?? 100,
      dashboardHours: _prefs.getInt(_dashboardHoursKey) ?? 24,
    );
  }

  Future<void> save(AppSettings settings) async {
    await _prefs.setString(_themeKey, settings.theme.name);
    await _prefs.setInt(
      _dashboardRefreshKey,
      settings.dashboardRefresh.inSeconds,
    );
    await _prefs.setInt(_queryLogPollKey, settings.queryLogPoll.inSeconds);
    await _prefs.setInt(_queryLogLimitKey, settings.queryLogLimit);
    await _prefs.setInt(_dashboardHoursKey, settings.dashboardHours);
    if (settings.activeProfileId == null) {
      await _prefs.remove(_activeProfileKey);
    } else {
      await _prefs.setString(_activeProfileKey, settings.activeProfileId!);
    }
  }
}

class SettingsController extends StateNotifier<AppSettings> {
  SettingsController(this._store) : super(_store.load());

  final SettingsStore _store;

  Future<void> _update(AppSettings settings) async {
    state = settings;
    await _store.save(settings);
  }

  Future<void> setTheme(AppThemeSetting theme) =>
      _update(state.copyWith(theme: theme));

  Future<void> setDashboardRefresh(Duration duration) =>
      _update(state.copyWith(dashboardRefresh: duration));

  Future<void> setQueryLogPoll(Duration duration) =>
      _update(state.copyWith(queryLogPoll: duration));

  Future<void> setQueryLogLimit(int limit) =>
      _update(state.copyWith(queryLogLimit: limit));

  Future<void> setDashboardHours(int hours) =>
      _update(state.copyWith(dashboardHours: hours));

  Future<void> setActiveProfile(String? profileId) => _update(
        profileId == null
            ? state.copyWith(clearActiveProfile: true)
            : state.copyWith(activeProfileId: profileId),
      );
}
