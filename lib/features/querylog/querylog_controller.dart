import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../app/providers.dart';
import '../../core/errors.dart';
import '../../core/http_client.dart';
import '../../data/api/adguard_api.dart';
import '../../data/models/models.dart';

class QueryLogFilter {
  const QueryLogFilter({this.search = '', this.reasons = const []});

  final String search;
  final List<String> reasons;

  bool get isActive => search.trim().isNotEmpty || reasons.isNotEmpty;

  QueryLogFilter copyWith({
    String? search,
    List<String>? reasons,
    bool clearReasons = false,
  }) {
    return QueryLogFilter(
      search: search ?? this.search,
      reasons: clearReasons ? const [] : (reasons ?? this.reasons),
    );
  }
}

class QueryLogState {
  const QueryLogState({
    this.items = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = true,
    this.atCap = false,
    this.live = false,
    this.error,
    this.filter = const QueryLogFilter(),
  });

  final List<QueryLogItem> items;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final bool atCap;
  final bool live;
  final Object? error;
  final QueryLogFilter filter;

  QueryLogState copyWith({
    List<QueryLogItem>? items,
    bool? loading,
    bool? loadingMore,
    bool? hasMore,
    bool? atCap,
    bool? live,
    Object? error,
    bool clearError = false,
    QueryLogFilter? filter,
  }) {
    return QueryLogState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      hasMore: hasMore ?? this.hasMore,
      atCap: atCap ?? this.atCap,
      live: live ?? this.live,
      error: clearError ? null : (error ?? this.error),
      filter: filter ?? this.filter,
    );
  }
}

class QueryLogController extends StateNotifier<QueryLogState> {
  QueryLogController(this._ref, this._limit) : super(const QueryLogState()) {
    _ref.listen<String?>(
      activeProfileProvider.select((profile) => profile?.id),
      (previous, next) {
        if (previous != next) {
          resetForServerChange();
        }
      },
    );
  }

  final Ref _ref;
  final int _limit;

  Timer? _timer;
  Timer? _retryTimer;
  bool _polling = false;
  bool _wantLive = false;
  Duration _liveInterval = Duration.zero;
  int _generation = 0;
  int _pollFailures = 0;

  static const int maxItems = 2000;
  static const int _pollPageSize = 100;
  static const int _maxPollPages = 5;
  static const Duration _maxBackoff = Duration(seconds: 30);

  bool get wantsLive => _wantLive;

  @override
  void dispose() {
    _timer?.cancel();
    _retryTimer?.cancel();
    super.dispose();
  }

  Future<AdGuardApi> _api() async {
    final connection = await _ref.read(activeConnectionProvider.future);
    if (connection == null) throw AppError.noServerSelected();
    return connection.api;
  }

  bool get _hasFilter => state.filter.isActive;

  void resetForServerChange() {
    _generation++;
    _pollFailures = 0;
    _retryTimer?.cancel();
    _retryTimer = null;
    final live = _wantLive && _liveInterval > Duration.zero;
    state = QueryLogState(live: live);
    if (live) {
      _armLiveTimer(_liveInterval);
    }
  }

  Future<void> load() async {
    final generation = ++_generation;
    state = state.copyWith(loading: true, clearError: true);
    try {
      final api = await _api();
      if (generation != _generation) return;
      final result = await api.queryLog.query(
        limit: _limit,
        search: _hasFilter ? state.filter.search : null,
        reasons: state.filter.reasons.isEmpty ? null : state.filter.reasons,
      );
      if (generation != _generation) return;
      final atCap = result.data.length >= maxItems;
      state = state.copyWith(
        items: atCap ? result.data.sublist(0, maxItems) : result.data,
        loading: false,
        loadingMore: false,
        hasMore: !atCap && result.data.length >= _limit,
        atCap: atCap,
      );
    } catch (error) {
      if (generation != _generation) return;
      state = state.copyWith(loading: false, error: error);
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    if (state.items.length >= maxItems) {
      state = state.copyWith(hasMore: false, atCap: true);
      return;
    }
    if (state.items.isEmpty) {
      await load();
      return;
    }
    final generation = _generation;
    state = state.copyWith(loadingMore: true, clearError: true);
    try {
      final api = await _api();
      if (generation != _generation) return;
      final last = state.items.last.time;
      final result = await api.queryLog.query(
        olderThan: last,
        limit: _limit,
        search: _hasFilter ? state.filter.search : null,
        reasons: state.filter.reasons.isEmpty ? null : state.filter.reasons,
      );
      if (generation != _generation) return;
      final merged = _merge(state.items, result.data);
      final atCap = merged.length >= maxItems;
      state = state.copyWith(
        items: merged.length > maxItems ? merged.sublist(0, maxItems) : merged,
        loadingMore: false,
        hasMore: !atCap && result.data.length >= _limit,
        atCap: atCap,
      );
    } catch (error) {
      if (generation != _generation) return;
      state = state.copyWith(loadingMore: false, error: error);
    }
  }

  Future<void> setSearch(String value) async {
    if (state.filter.search == value) return;
    state = state.copyWith(filter: state.filter.copyWith(search: value));
    await load();
  }

  Future<void> setReasons(List<String> reasons) async {
    state = state.copyWith(filter: state.filter.copyWith(reasons: reasons));
    await load();
  }

  /// Sets the filter the query log screen will load with next, e.g. when a
  /// dashboard tile opens the log. Does not fetch; the screen loads on open.
  void presetFilter({List<String> reasons = const []}) {
    state = state.copyWith(filter: QueryLogFilter(reasons: reasons));
  }

  Future<void> clearFilter() async {
    stopLive();
    state = const QueryLogState(live: false);
    await load();
  }

  void startLive(Duration interval) {
    _timer?.cancel();
    _retryTimer?.cancel();
    _retryTimer = null;
    _liveInterval = interval;
    if (interval <= Duration.zero) {
      _wantLive = false;
      state = state.copyWith(live: false);
      return;
    }
    _wantLive = true;
    _pollFailures = 0;
    state = state.copyWith(live: true);
    _armLiveTimer(interval);
  }

  void stopLive() {
    _wantLive = false;
    _timer?.cancel();
    _timer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _pollFailures = 0;
    if (state.live) {
      state = state.copyWith(live: false);
    }
  }

  /// Stops the timer while the app is in the background without forgetting
  /// whether the user wanted live mode.
  void pauseLive() {
    _timer?.cancel();
    _timer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void resumeLive() {
    if (!_wantLive || _liveInterval <= Duration.zero) return;
    state = state.copyWith(live: true);
    _armLiveTimer(_liveInterval);
    unawaited(_poll());
  }

  void _armLiveTimer(Duration interval) {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => _poll());
  }

  Future<void> _poll() async {
    // A poll can outlast the interval (slow link, or paging back after a
    // burst); overlapping polls would merge against the same stale list.
    if (_polling || state.loading || state.loadingMore) return;
    if (!_wantLive) return;
    final generation = _generation;
    _polling = true;
    try {
      final api = await _api();
      if (generation != _generation) return;
      final known = state.items.map((item) => item.dedupeKey).toSet();
      final fresh = <QueryLogItem>[];
      DateTime? olderThan;
      // Page backwards until the newest page overlaps what we already show, so
      // a burst of more than one page between polls leaves no gap. Bounded so a
      // very busy server cannot make one poll unbounded.
      for (var page = 0; page < _maxPollPages; page++) {
        final result = await api.queryLog.query(
          olderThan: olderThan,
          limit: _pollPageSize,
          search: _hasFilter ? state.filter.search : null,
          reasons: state.filter.reasons.isEmpty ? null : state.filter.reasons,
        );
        if (generation != _generation) return;
        final unseen = result.data
            .where((item) => !known.contains(item.dedupeKey))
            .toList(growable: false);
        fresh.addAll(unseen);
        final reachedKnown = unseen.length < result.data.length;
        if (reachedKnown ||
            known.isEmpty ||
            result.data.length < _pollPageSize ||
            result.data.last.time == null) {
          break;
        }
        olderThan = result.data.last.time;
      }
      if (generation != _generation) return;
      _pollFailures = 0;
      if (state.error != null) {
        state = state.copyWith(clearError: true);
      }
      if (fresh.isEmpty) return;
      final merged = [...fresh, ...state.items];
      final atCap = merged.length >= maxItems;
      state = state.copyWith(
        items: merged.length > maxItems ? merged.sublist(0, maxItems) : merged,
        atCap: atCap || state.atCap,
        hasMore: atCap ? false : state.hasMore,
      );
    } catch (error) {
      if (generation != _generation) return;
      final mapped = mapError(error);
      if (_isTransient(mapped) && _wantLive) {
        _pollFailures++;
        state = state.copyWith(live: true, error: error);
        _scheduleRetry();
      } else {
        _wantLive = false;
        _timer?.cancel();
        _timer = null;
        _retryTimer?.cancel();
        _retryTimer = null;
        state = state.copyWith(live: false, error: error);
      }
    } finally {
      _polling = false;
    }
  }

  bool _isTransient(AppError error) {
    return error.isRetryable || error.kind == AppErrorKind.rateLimited;
  }

  void _scheduleRetry() {
    _timer?.cancel();
    _timer = null;
    _retryTimer?.cancel();
    final shift = (_pollFailures - 1).clamp(0, 5);
    var delay = _liveInterval * (1 << shift);
    if (delay > _maxBackoff) delay = _maxBackoff;
    if (delay <= Duration.zero) delay = const Duration(seconds: 1);
    _retryTimer = Timer(delay, () {
      if (!_wantLive) return;
      _armLiveTimer(_liveInterval);
      unawaited(_poll());
    });
  }

  Future<void> clearLog() async {
    final api = await _api();
    await api.queryLog.clear();
    state = state.copyWith(items: const [], atCap: false, clearError: true);
  }

  List<QueryLogItem> _merge(
    List<QueryLogItem> current,
    List<QueryLogItem> incoming,
  ) {
    final seen = <String>{};
    final result = <QueryLogItem>[];
    for (final item in [...current, ...incoming]) {
      if (seen.add(item.dedupeKey)) {
        result.add(item);
      }
    }
    result.sort((a, b) {
      final left = a.time?.millisecondsSinceEpoch ?? 0;
      final right = b.time?.millisecondsSinceEpoch ?? 0;
      return right.compareTo(left);
    });
    return result;
  }
}

final queryLogControllerProvider =
    StateNotifierProvider<QueryLogController, QueryLogState>((ref) {
      return QueryLogController(
        ref,
        ref.watch(
          settingsProvider.select((settings) => settings.queryLogLimit),
        ),
      );
    });
