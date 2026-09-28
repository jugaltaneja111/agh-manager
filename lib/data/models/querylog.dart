import 'filtering.dart';
import 'json_utils.dart';

class FilteringReasons {
  const FilteringReasons._();

  static const String notFilteredNotFound = 'NotFilteredNotFound';
  static const String notFilteredWhiteList = 'NotFilteredWhiteList';
  static const String notFilteredError = 'NotFilteredError';
  static const String filteredBlackList = 'FilteredBlackList';
  static const String filteredSafeBrowsing = 'FilteredSafeBrowsing';
  static const String filteredParental = 'FilteredParental';
  static const String filteredInvalid = 'FilteredInvalid';
  static const String filteredSafeSearch = 'FilteredSafeSearch';
  static const String filteredBlockedService = 'FilteredBlockedService';
  static const String rewrite = 'Rewrite';
  static const String rewriteEtcHosts = 'RewriteEtcHosts';
  static const String rewriteRule = 'RewriteRule';

  static const List<String> all = [
    notFilteredNotFound,
    notFilteredWhiteList,
    notFilteredError,
    filteredBlackList,
    filteredSafeBrowsing,
    filteredParental,
    filteredInvalid,
    filteredSafeSearch,
    filteredBlockedService,
    rewrite,
    rewriteEtcHosts,
    rewriteRule,
  ];

  static const List<String> blockedReasons = [
    filteredBlackList,
    filteredSafeBrowsing,
    filteredParental,
    filteredInvalid,
    filteredSafeSearch,
    filteredBlockedService,
  ];

  static const List<String> allowedReasons = [
    notFilteredNotFound,
    notFilteredWhiteList,
    notFilteredError,
  ];

  static String label(String? reason) {
    switch (reason) {
      case notFilteredNotFound:
        return 'Allowed';
      case notFilteredWhiteList:
        return 'Allowlisted';
      case notFilteredError:
        return 'Filter list error';
      case filteredBlackList:
        return 'Blocked by filter';
      case filteredSafeBrowsing:
        return 'Safe browsing';
      case filteredParental:
        return 'Parental control';
      case filteredInvalid:
        return 'Blocked (invalid)';
      case filteredSafeSearch:
        return 'Safe search';
      case filteredBlockedService:
        return 'Blocked service';
      case rewrite:
        return 'Rewritten';
      case rewriteEtcHosts:
        return 'Rewritten (/etc/hosts)';
      case rewriteRule:
        return 'Rewritten (rule)';
      default:
        return reason ?? 'Unknown';
    }
  }

  static bool isBlocked(String? reason) =>
      reason != null && reason.startsWith('Filtered');

  static bool isRewrite(String? reason) =>
      reason != null && reason.startsWith('Rewrite');

  static bool isAllowed(String? reason) =>
      reason != null && reason.startsWith('NotFiltered');
}

class DnsAnswer {
  const DnsAnswer({this.ttl = 0, this.type = '', this.value = ''});

  final int ttl;
  final String type;
  final String value;

  factory DnsAnswer.fromJson(Map<String, dynamic> json) {
    return DnsAnswer(
      ttl: asInt(json['ttl']),
      type: asString(json['type']),
      value: asString(json['value']),
    );
  }
}

class DnsQuestion {
  const DnsQuestion({
    this.klass = '',
    this.name = '',
    this.unicodeName = '',
    this.type = '',
  });

  final String klass;
  final String name;
  final String unicodeName;
  final String type;

  String get displayName => unicodeName.isNotEmpty
      ? unicodeName
      : name.replaceAll(RegExp(r'\.$'), '');

  factory DnsQuestion.fromJson(Map<String, dynamic> json) {
    return DnsQuestion(
      klass: asString(json['class']),
      name: asString(json['name']),
      unicodeName: asString(json['unicode_name']),
      type: asString(json['type']),
    );
  }
}

class QueryLogItemClientWhois {
  const QueryLogItemClientWhois(
      {this.city = '', this.country = '', this.orgname = ''});

  final String city;
  final String country;
  final String orgname;

  bool get isEmpty => city.isEmpty && country.isEmpty && orgname.isEmpty;

  factory QueryLogItemClientWhois.fromJson(Map<String, dynamic> json) {
    return QueryLogItemClientWhois(
      city: asString(json['city']),
      country: asString(json['country']),
      orgname: asString(json['orgname']),
    );
  }
}

class QueryLogItemClient {
  const QueryLogItemClient({
    this.disallowed = false,
    this.disallowedRule = '',
    this.name = '',
    this.whois = const QueryLogItemClientWhois(),
  });

  final bool disallowed;
  final String disallowedRule;
  final String name;
  final QueryLogItemClientWhois whois;

  factory QueryLogItemClient.fromJson(Map<String, dynamic> json) {
    return QueryLogItemClient(
      disallowed: asBool(json['disallowed']),
      disallowedRule: asString(json['disallowed_rule']),
      name: asString(json['name']),
      whois: QueryLogItemClientWhois.fromJson(asMap(json['whois'])),
    );
  }
}

class QueryLogItem {
  const QueryLogItem({
    this.answer = const [],
    this.originalAnswer = const [],
    this.cached = false,
    this.upstream = '',
    this.answerDnssec = false,
    this.client = '',
    this.clientId = '',
    this.clientInfo,
    this.clientProto = '',
    this.ecs = '',
    this.elapsedMs = 0,
    this.question,
    this.filterId,
    this.rule,
    this.rules = const [],
    this.reason = FilteringReasons.notFilteredNotFound,
    this.serviceName,
    this.status = '',
    this.time,
  });

  final List<DnsAnswer> answer;
  final List<DnsAnswer> originalAnswer;
  final bool cached;
  final String upstream;
  final bool answerDnssec;
  final String client;
  final String clientId;
  final QueryLogItemClient? clientInfo;
  final String clientProto;
  final String ecs;
  final double elapsedMs;
  final DnsQuestion? question;
  final int? filterId;
  final String? rule;
  final List<ResultRule> rules;
  final String reason;
  final String? serviceName;
  final String status;
  final DateTime? time;

  bool get isBlocked => FilteringReasons.isBlocked(reason);
  bool get isAllowed => FilteringReasons.isAllowed(reason);
  bool get isRewrite => FilteringReasons.isRewrite(reason);
  bool get isCached => cached;

  String get domain => question?.displayName ?? '';

  String get clientLabel {
    if (clientInfo != null && clientInfo!.name.isNotEmpty) {
      return clientInfo!.name;
    }
    if (client.isNotEmpty) return client;
    if (clientId.isNotEmpty) return clientId;
    return 'unknown client';
  }

  String get dedupeKey =>
      '${time?.millisecondsSinceEpoch ?? 0}|$client|$clientId|'
      '${question?.name ?? ''}|${question?.type ?? ''}|$status|$reason';

  factory QueryLogItem.fromJson(Map<String, dynamic> json) {
    return QueryLogItem(
      answer: asList(json['answer'])
          .map((element) => DnsAnswer.fromJson(asMap(element)))
          .toList(growable: false),
      originalAnswer: asList(json['original_answer'])
          .map((element) => DnsAnswer.fromJson(asMap(element)))
          .toList(growable: false),
      cached: asBool(json['cached']),
      upstream: asString(json['upstream']),
      answerDnssec: asBool(json['answer_dnssec']),
      client: asString(json['client']),
      clientId: asString(json['client_id']),
      clientInfo: json['client_info'] == null
          ? null
          : QueryLogItemClient.fromJson(asMap(json['client_info'])),
      clientProto: asString(json['client_proto']),
      ecs: asString(json['ecs']),
      elapsedMs: asDouble(json['elapsedMs']),
      question: json['question'] == null
          ? null
          : DnsQuestion.fromJson(asMap(json['question'])),
      filterId: asIntOrNull(json['filterId']),
      rule: asStringOrNull(json['rule']),
      rules: asList(json['rules'])
          .map((element) => ResultRule.fromJson(asMap(element)))
          .toList(growable: false),
      reason: asString(json['reason'], FilteringReasons.notFilteredNotFound),
      serviceName: asStringOrNull(json['service_name']),
      status: asString(json['status']),
      time: asDate(json['time']),
    );
  }
}

class QueryLog {
  const QueryLog({this.oldest, this.data = const []});

  final DateTime? oldest;
  final List<QueryLogItem> data;

  factory QueryLog.fromJson(Map<String, dynamic> json) {
    return QueryLog(
      oldest: asDate(json['oldest']),
      data: asList(json['data'])
          .map((element) => QueryLogItem.fromJson(asMap(element)))
          .toList(growable: false),
    );
  }
}

class QueryLogSettings {
  const QueryLogSettings({
    this.enabled = true,
    this.interval = 0,
    this.anonymizeClientIp = false,
    this.ignored = const [],
    this.ignoredEnabled = false,
  });

  final bool enabled;
  final double interval;
  final bool anonymizeClientIp;
  final List<String> ignored;
  final bool ignoredEnabled;

  static const List<double> intervalOptions = [0.25, 1, 7, 30, 90];

  static String intervalLabel(double days) {
    if (days <= 0.25) return '6 hours';
    if (days == 1) return '24 hours';
    return '${days.toStringAsFixed(0)} days';
  }

  QueryLogSettings copyWith({
    bool? enabled,
    double? interval,
    bool? anonymizeClientIp,
    List<String>? ignored,
    bool? ignoredEnabled,
  }) {
    return QueryLogSettings(
      enabled: enabled ?? this.enabled,
      interval: interval ?? this.interval,
      anonymizeClientIp: anonymizeClientIp ?? this.anonymizeClientIp,
      ignored: ignored ?? this.ignored,
      ignoredEnabled: ignoredEnabled ?? this.ignoredEnabled,
    );
  }

  factory QueryLogSettings.fromJson(Map<String, dynamic> json) {
    return QueryLogSettings(
      enabled: asBool(json['enabled'], true),
      interval: asDouble(json['interval']),
      anonymizeClientIp: asBool(json['anonymize_client_ip']),
      ignored: asStringList(json['ignored']),
      ignoredEnabled: asBool(json['ignored_enabled']),
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'interval': interval,
        'anonymize_client_ip': anonymizeClientIp,
        'ignored': ignored,
        'ignored_enabled': ignoredEnabled,
      };
}
