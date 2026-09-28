import 'json_utils.dart';

class Stats {
  const Stats({
    this.timeUnits = 'hours',
    this.numDnsQueries = 0,
    this.numBlockedFiltering = 0,
    this.numReplacedSafebrowsing = 0,
    this.numReplacedSafesearch = 0,
    this.numReplacedParental = 0,
    this.avgProcessingTime = 0,
    this.topQueriedDomains = const {},
    this.topClients = const {},
    this.topBlockedDomains = const {},
    this.topUpstreamsResponses = const {},
    this.topUpstreamsAvgTime = const {},
    this.dnsQueries = const [],
    this.blockedFiltering = const [],
    this.replacedSafebrowsing = const [],
    this.replacedParental = const [],
  });

  final String timeUnits;
  final int numDnsQueries;
  final int numBlockedFiltering;
  final int numReplacedSafebrowsing;
  final int numReplacedSafesearch;
  final int numReplacedParental;
  final double avgProcessingTime;
  final Map<String, num> topQueriedDomains;
  final Map<String, num> topClients;
  final Map<String, num> topBlockedDomains;
  final Map<String, num> topUpstreamsResponses;
  final Map<String, num> topUpstreamsAvgTime;
  final List<int> dnsQueries;
  final List<int> blockedFiltering;
  final List<int> replacedSafebrowsing;
  final List<int> replacedParental;

  int get numBlockedTotal =>
      numBlockedFiltering + numReplacedSafebrowsing + numReplacedParental;

  double get blockedRatio =>
      numDnsQueries <= 0 ? 0 : numBlockedTotal / numDnsQueries;

  static Map<String, num> _parseTop(Object? value) {
    final result = <String, num>{};
    for (final element in asList(value)) {
      final map = asMap(element);
      map.forEach((key, item) {
        if (key == 'domain_or_ip') return;
        final parsed = asDoubleOrNull(item);
        if (parsed != null) result[key] = parsed;
      });
    }
    return result;
  }

  static List<int> _parseSeries(Object? value) {
    return asList(value)
        .map((element) => asInt(element))
        .toList(growable: false);
  }

  factory Stats.fromJson(Map<String, dynamic> json) {
    return Stats(
      timeUnits: asString(json['time_units'], 'hours'),
      numDnsQueries: asInt(json['num_dns_queries']),
      numBlockedFiltering: asInt(json['num_blocked_filtering']),
      numReplacedSafebrowsing: asInt(json['num_replaced_safebrowsing']),
      numReplacedSafesearch: asInt(json['num_replaced_safesearch']),
      numReplacedParental: asInt(json['num_replaced_parental']),
      avgProcessingTime: asDouble(json['avg_processing_time']),
      topQueriedDomains: _parseTop(json['top_queried_domains']),
      topClients: _parseTop(json['top_clients']),
      topBlockedDomains: _parseTop(json['top_blocked_domains']),
      topUpstreamsResponses: _parseTop(json['top_upstreams_responses']),
      topUpstreamsAvgTime: _parseTop(json['top_upstreams_avg_time']),
      dnsQueries: _parseSeries(json['dns_queries']),
      blockedFiltering: _parseSeries(json['blocked_filtering']),
      replacedSafebrowsing: _parseSeries(json['replaced_safebrowsing']),
      replacedParental: _parseSeries(json['replaced_parental']),
    );
  }

  static const Stats empty = Stats();
}

class StatsSettings {
  const StatsSettings({
    this.enabled = true,
    this.interval = 0,
    this.ignored = const [],
    this.ignoredEnabled = false,
  });

  final bool enabled;
  final double interval;
  final List<String> ignored;
  final bool ignoredEnabled;

  static const List<int> intervalOptions = [0, 1, 7, 30, 90];
  static const List<int> dashboardHoursOptions = [1, 6, 12, 24, 168];

  static String intervalLabel(int days) {
    if (days == 0) return 'Disabled';
    if (days == 1) return '24 hours';
    return '$days days';
  }

  StatsSettings copyWith({
    bool? enabled,
    double? interval,
    List<String>? ignored,
    bool? ignoredEnabled,
  }) {
    return StatsSettings(
      enabled: enabled ?? this.enabled,
      interval: interval ?? this.interval,
      ignored: ignored ?? this.ignored,
      ignoredEnabled: ignoredEnabled ?? this.ignoredEnabled,
    );
  }

  factory StatsSettings.fromJson(Map<String, dynamic> json) {
    return StatsSettings(
      enabled: asBool(json['enabled'], true),
      interval: asDouble(json['interval']),
      ignored: asStringList(json['ignored']),
      ignoredEnabled: asBool(json['ignored_enabled']),
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'interval': interval,
        'ignored': ignored,
        'ignored_enabled': ignoredEnabled,
      };
}
