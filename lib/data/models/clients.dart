import 'json_utils.dart';
import 'security.dart';

class Client {
  const Client({
    this.name = '',
    this.ids = const [],
    this.useGlobalSettings = true,
    this.filteringEnabled = true,
    this.parentalEnabled = true,
    this.safebrowsingEnabled = true,
    this.safesearchEnabled = true,
    this.safeSearch,
    this.useGlobalBlockedServices = true,
    this.blockedServicesSchedule,
    this.blockedServices = const [],
    this.upstreams = const [],
    this.tags = const [],
    this.ignoreQuerylog,
    this.ignoreStatistics,
    this.upstreamsCacheEnabled,
    this.upstreamsCacheSize,
    this.disallowed,
    this.disallowedRule,
    this.whoisInfo = const {},
  });

  final String name;
  final List<String> ids;
  final bool useGlobalSettings;
  final bool filteringEnabled;
  final bool parentalEnabled;
  final bool safebrowsingEnabled;
  final bool safesearchEnabled;
  final SafeSearchConfig? safeSearch;
  final bool useGlobalBlockedServices;
  final Schedule? blockedServicesSchedule;
  final List<String> blockedServices;
  final List<String> upstreams;
  final List<String> tags;
  final bool? ignoreQuerylog;
  final bool? ignoreStatistics;
  final bool? upstreamsCacheEnabled;
  final int? upstreamsCacheSize;
  final bool? disallowed;
  final String? disallowedRule;
  final Map<String, String> whoisInfo;

  bool get isBlocked => disallowed ?? false;

  Client copyWith({
    String? name,
    List<String>? ids,
    bool? useGlobalSettings,
    bool? filteringEnabled,
    bool? parentalEnabled,
    bool? safebrowsingEnabled,
    bool? safesearchEnabled,
    SafeSearchConfig? safeSearch,
    bool? useGlobalBlockedServices,
    Schedule? blockedServicesSchedule,
    List<String>? blockedServices,
    List<String>? upstreams,
    List<String>? tags,
    bool? ignoreQuerylog,
    bool? ignoreStatistics,
    bool? upstreamsCacheEnabled,
    int? upstreamsCacheSize,
  }) {
    return Client(
      name: name ?? this.name,
      ids: ids ?? this.ids,
      useGlobalSettings: useGlobalSettings ?? this.useGlobalSettings,
      filteringEnabled: filteringEnabled ?? this.filteringEnabled,
      parentalEnabled: parentalEnabled ?? this.parentalEnabled,
      safebrowsingEnabled: safebrowsingEnabled ?? this.safebrowsingEnabled,
      safesearchEnabled: safesearchEnabled ?? this.safesearchEnabled,
      safeSearch: safeSearch ?? this.safeSearch,
      useGlobalBlockedServices:
          useGlobalBlockedServices ?? this.useGlobalBlockedServices,
      blockedServicesSchedule:
          blockedServicesSchedule ?? this.blockedServicesSchedule,
      blockedServices: blockedServices ?? this.blockedServices,
      upstreams: upstreams ?? this.upstreams,
      tags: tags ?? this.tags,
      ignoreQuerylog: ignoreQuerylog ?? this.ignoreQuerylog,
      ignoreStatistics: ignoreStatistics ?? this.ignoreStatistics,
      upstreamsCacheEnabled:
          upstreamsCacheEnabled ?? this.upstreamsCacheEnabled,
      upstreamsCacheSize: upstreamsCacheSize ?? this.upstreamsCacheSize,
      disallowed: disallowed,
      disallowedRule: disallowedRule,
      whoisInfo: whoisInfo,
    );
  }

  factory Client.fromJson(Map<String, dynamic> json) {
    return Client(
      name: asString(json['name']),
      ids: asStringList(json['ids']),
      useGlobalSettings: asBool(json['use_global_settings'], true),
      filteringEnabled: asBool(json['filtering_enabled'], true),
      parentalEnabled: asBool(json['parental_enabled'], true),
      safebrowsingEnabled: asBool(json['safebrowsing_enabled'], true),
      safesearchEnabled: asBool(json['safesearch_enabled'], true),
      safeSearch: json['safe_search'] == null
          ? null
          : SafeSearchConfig.fromJson(asMap(json['safe_search'])),
      useGlobalBlockedServices:
          asBool(json['use_global_blocked_services'], true),
      blockedServicesSchedule: json['blocked_services_schedule'] == null
          ? null
          : Schedule.fromJson(asMap(json['blocked_services_schedule'])),
      blockedServices: asStringList(json['blocked_services']),
      upstreams: asStringList(json['upstreams']),
      tags: asStringList(json['tags']),
      ignoreQuerylog: asBoolOrNull(json['ignore_querylog']),
      ignoreStatistics: asBoolOrNull(json['ignore_statistics']),
      upstreamsCacheEnabled: asBoolOrNull(json['upstreams_cache_enabled']),
      upstreamsCacheSize: asIntOrNull(json['upstreams_cache_size']),
      disallowed: asBoolOrNull(json['disallowed']),
      disallowedRule: asStringOrNull(json['disallowed_rule']),
      whoisInfo: asStringMap(json['whois_info']),
    );
  }

  Map<String, dynamic> toJson() {
    return pruneNulls({
      'name': name,
      'ids': ids,
      'use_global_settings': useGlobalSettings,
      'filtering_enabled': filteringEnabled,
      'parental_enabled': parentalEnabled,
      'safebrowsing_enabled': safebrowsingEnabled,
      'safe_search': safeSearch?.toJson(),
      'use_global_blocked_services': useGlobalBlockedServices,
      'blocked_services_schedule': blockedServicesSchedule?.toJson(),
      'blocked_services': blockedServices,
      'upstreams': upstreams,
      'tags': tags,
      'ignore_querylog': ignoreQuerylog,
      'ignore_statistics': ignoreStatistics,
      'upstreams_cache_enabled': upstreamsCacheEnabled,
      'upstreams_cache_size': upstreamsCacheSize,
    });
  }
}

class ClientUpdateRequest {
  const ClientUpdateRequest({required this.name, required this.data});

  final String name;
  final Client data;

  Map<String, dynamic> toJson() => {
        'name': name,
        'data': data.toJson(),
      };
}

class ClientDeleteRequest {
  const ClientDeleteRequest(this.name);

  final String name;

  Map<String, dynamic> toJson() => {'name': name};
}

class ClientSearchRequest {
  const ClientSearchRequest(this.ids);

  final List<String> ids;

  Map<String, dynamic> toJson() => {
        'clients': ids.map((id) => {'id': id}).toList(),
      };
}

class ClientAuto {
  const ClientAuto({
    this.ip = '',
    this.name = '',
    this.source = '',
    this.whoisInfo = const {},
  });

  final String ip;
  final String name;
  final String source;
  final Map<String, String> whoisInfo;

  String get label => name.isNotEmpty ? name : ip;

  factory ClientAuto.fromJson(Map<String, dynamic> json) {
    return ClientAuto(
      ip: asString(json['ip']),
      name: asString(json['name']),
      source: asString(json['source']),
      whoisInfo: asStringMap(json['whois_info']),
    );
  }
}

class ClientsResponse {
  const ClientsResponse({
    this.clients = const [],
    this.autoClients = const [],
    this.supportedTags = const [],
  });

  final List<Client> clients;
  final List<ClientAuto> autoClients;
  final List<String> supportedTags;

  factory ClientsResponse.fromJson(Map<String, dynamic> json) {
    return ClientsResponse(
      clients: asList(json['clients'])
          .map((element) => Client.fromJson(asMap(element)))
          .toList(growable: false),
      autoClients: asList(json['auto_clients'])
          .map((element) => ClientAuto.fromJson(asMap(element)))
          .toList(growable: false),
      supportedTags: asStringList(json['supported_tags']),
    );
  }
}

class ClientSearchEntry {
  const ClientSearchEntry({required this.id, required this.client});

  final String id;
  final Client client;
}

class AccessList {
  const AccessList({
    this.allowedClients = const [],
    this.disallowedClients = const [],
    this.blockedHosts = const [],
  });

  final List<String> allowedClients;
  final List<String> disallowedClients;
  final List<String> blockedHosts;

  AccessList copyWith({
    List<String>? allowedClients,
    List<String>? disallowedClients,
    List<String>? blockedHosts,
  }) {
    return AccessList(
      allowedClients: allowedClients ?? this.allowedClients,
      disallowedClients: disallowedClients ?? this.disallowedClients,
      blockedHosts: blockedHosts ?? this.blockedHosts,
    );
  }

  factory AccessList.fromJson(Map<String, dynamic> json) {
    return AccessList(
      allowedClients: asStringList(json['allowed_clients']),
      disallowedClients: asStringList(json['disallowed_clients']),
      blockedHosts: asStringList(json['blocked_hosts']),
    );
  }

  Map<String, dynamic> toJson() => {
        'allowed_clients': allowedClients,
        'disallowed_clients': disallowedClients,
        'blocked_hosts': blockedHosts,
      };
}
