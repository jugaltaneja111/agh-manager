import 'json_utils.dart';

class ResultRule {
  const ResultRule({this.filterListId, this.text = ''});

  final int? filterListId;
  final String text;

  factory ResultRule.fromJson(Map<String, dynamic> json) {
    return ResultRule(
      filterListId: asIntOrNull(json['filter_list_id']),
      text: asString(json['text']),
    );
  }
}

class FilterSubscription {
  const FilterSubscription({
    required this.enabled,
    required this.id,
    required this.name,
    required this.url,
    this.rulesCount = 0,
    this.lastUpdated,
  });

  final bool enabled;
  final int id;
  final String name;
  final String url;
  final int rulesCount;
  final DateTime? lastUpdated;

  FilterSubscription copyWith({
    bool? enabled,
    String? name,
    String? url,
  }) {
    return FilterSubscription(
      enabled: enabled ?? this.enabled,
      id: id,
      name: name ?? this.name,
      url: url ?? this.url,
      rulesCount: rulesCount,
      lastUpdated: lastUpdated,
    );
  }

  factory FilterSubscription.fromJson(Map<String, dynamic> json) {
    return FilterSubscription(
      enabled: asBool(json['enabled'], true),
      id: asInt(json['id']),
      name: asString(json['name']),
      url: asString(json['url']),
      rulesCount: asInt(json['rules_count']),
      lastUpdated: asDate(json['last_updated']),
    );
  }
}

class FilterStatus {
  const FilterStatus({
    this.enabled = true,
    this.interval = 24,
    this.filters = const [],
    this.whitelistFilters = const [],
    this.userRules = const [],
  });

  final bool enabled;
  final int interval;
  final List<FilterSubscription> filters;
  final List<FilterSubscription> whitelistFilters;
  final List<String> userRules;

  int get totalRulesCount =>
      filters.fold(0, (sum, filter) => sum + filter.rulesCount) +
      whitelistFilters.fold(0, (sum, filter) => sum + filter.rulesCount);

  factory FilterStatus.fromJson(Map<String, dynamic> json) {
    return FilterStatus(
      enabled: asBool(json['enabled'], true),
      interval: asInt(json['interval'], 24),
      filters: asList(json['filters'])
          .map((element) => FilterSubscription.fromJson(asMap(element)))
          .toList(growable: false),
      whitelistFilters: asList(json['whitelist_filters'])
          .map((element) => FilterSubscription.fromJson(asMap(element)))
          .toList(growable: false),
      userRules: asStringList(json['user_rules']),
    );
  }
}

class FilterConfig {
  const FilterConfig({required this.enabled, required this.interval});

  final bool enabled;
  final int interval;

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'interval': interval,
      };
}

class AddFilterRequest {
  const AddFilterRequest({
    required this.name,
    required this.url,
    required this.whitelist,
  });

  final String name;
  final String url;
  final bool whitelist;

  Map<String, dynamic> toJson() => {
        'name': name,
        'url': url,
        'whitelist': whitelist,
      };
}

class RemoveFilterRequest {
  const RemoveFilterRequest({required this.url, required this.whitelist});

  final String url;
  final bool whitelist;

  Map<String, dynamic> toJson() => {
        'url': url,
        'whitelist': whitelist,
      };
}

class FilterSetUrlData {
  const FilterSetUrlData({
    required this.enabled,
    required this.name,
    required this.url,
  });

  final bool enabled;
  final String name;
  final String url;

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'name': name,
        'url': url,
      };
}

class FilterSetUrlRequest {
  const FilterSetUrlRequest({
    required this.url,
    required this.whitelist,
    required this.data,
  });

  final String url;
  final bool whitelist;
  final FilterSetUrlData data;

  Map<String, dynamic> toJson() => {
        'url': url,
        'whitelist': whitelist,
        'data': data.toJson(),
      };
}

class FilterRefreshRequest {
  const FilterRefreshRequest({this.whitelist = false});

  final bool whitelist;

  Map<String, dynamic> toJson() => {'whitelist': whitelist};
}

class FilterRefreshResult {
  const FilterRefreshResult({this.updated = 0});

  final int updated;

  factory FilterRefreshResult.fromJson(Map<String, dynamic> json) {
    return FilterRefreshResult(updated: asInt(json['updated']));
  }
}

class FilterCheckHostResponse {
  const FilterCheckHostResponse({
    this.reason = '',
    this.filterId,
    this.rule,
    this.rules = const [],
    this.serviceName,
    this.cname,
    this.ipAddrs = const [],
  });

  final String reason;
  final int? filterId;
  final String? rule;
  final List<ResultRule> rules;
  final String? serviceName;
  final String? cname;
  final List<String> ipAddrs;

  factory FilterCheckHostResponse.fromJson(Map<String, dynamic> json) {
    return FilterCheckHostResponse(
      reason: asString(json['reason']),
      filterId: asIntOrNull(json['filter_id']),
      rule: asStringOrNull(json['rule']),
      rules: asList(json['rules'])
          .map((element) => ResultRule.fromJson(asMap(element)))
          .toList(growable: false),
      serviceName: asStringOrNull(json['service_name']),
      cname: asStringOrNull(json['cname']),
      ipAddrs: asStringList(json['ip_addrs']),
    );
  }
}

class SetRulesRequest {
  const SetRulesRequest(this.rules);

  final List<String> rules;

  Map<String, dynamic> toJson() => {'rules': rules};
}

class BlockDomainRequest {
  const BlockDomainRequest({
    required this.domain,
    required this.allow,
  });

  final String domain;
  final bool allow;

  String get rule =>
      allow ? '@@||$domain^' : '||$domain^';
}
