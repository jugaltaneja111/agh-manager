import 'json_utils.dart';

class DnsConfig {
  const DnsConfig({
    this.upstreamDns = const [],
    this.bootstrapDns = const [],
    this.fallbackDns = const [],
    this.upstreamDnsFile = '',
    this.protectionEnabled = true,
    this.ratelimit = 20,
    this.ratelimitSubnetLenIpv4 = 24,
    this.ratelimitSubnetLenIpv6 = 56,
    this.ratelimitWhitelist = const [],
    this.blockingMode = 'default',
    this.blockingIpv4 = '',
    this.blockingIpv6 = '',
    this.blockedResponseTtl = 10,
    this.protectionDisabledUntil,
    this.ednsCsEnabled = false,
    this.ednsCsUseCustom = false,
    this.ednsCsCustomIp = '',
    this.disableIpv6 = false,
    this.dnssecEnabled = false,
    this.cacheSize = 4194304,
    this.cacheTtlMin = 0,
    this.cacheTtlMax = 0,
    this.cacheEnabled = true,
    this.cacheOptimistic = false,
    this.upstreamMode = 'load_balance',
    this.usePrivatePtrResolvers = true,
    this.resolveClients = true,
    this.localPtrUpstreams = const [],
    this.upstreamTimeout = 10,
    this.defaultLocalPtrUpstreams = const [],
  });

  final List<String> upstreamDns;
  final List<String> bootstrapDns;
  final List<String> fallbackDns;
  final String upstreamDnsFile;
  final bool protectionEnabled;
  final int ratelimit;
  final int ratelimitSubnetLenIpv4;
  final int ratelimitSubnetLenIpv6;
  final List<String> ratelimitWhitelist;
  final String blockingMode;
  final String blockingIpv4;
  final String blockingIpv6;
  final int blockedResponseTtl;
  final DateTime? protectionDisabledUntil;
  final bool ednsCsEnabled;
  final bool ednsCsUseCustom;
  final String ednsCsCustomIp;
  final bool disableIpv6;
  final bool dnssecEnabled;
  final int cacheSize;
  final int cacheTtlMin;
  final int cacheTtlMax;
  final bool cacheEnabled;
  final bool cacheOptimistic;
  final String upstreamMode;
  final bool usePrivatePtrResolvers;
  final bool resolveClients;
  final List<String> localPtrUpstreams;
  final int upstreamTimeout;
  final List<String> defaultLocalPtrUpstreams;

  String get effectiveUpstreamMode =>
      upstreamMode.isEmpty ? 'load_balance' : upstreamMode;

  static const List<String> blockingModes = [
    'default',
    'refused',
    'nxdomain',
    'null_ip',
    'custom_ip',
  ];

  static const List<String> upstreamModes = [
    'load_balance',
    'parallel',
    'fastest_addr',
  ];

  static String blockingModeLabel(String mode) {
    switch (mode) {
      case 'default':
        return 'Default (0.0.0.0 / ::)';
      case 'refused':
        return 'REFUSED';
      case 'nxdomain':
        return 'NXDOMAIN';
      case 'null_ip':
        return 'Null IP';
      case 'custom_ip':
        return 'Custom IP';
      default:
        return mode;
    }
  }

  static String _normalizeUpstreamMode(Object? value) {
    final mode = asString(value, 'load_balance');
    if (mode.isEmpty) return 'load_balance';
    return upstreamModes.contains(mode) ? mode : 'load_balance';
  }

  static String upstreamModeLabel(String mode) {    switch (mode) {
      case 'load_balance':
      case '':
        return 'Load balancing';
      case 'parallel':
        return 'Parallel queries';
      case 'fastest_addr':
        return 'Fastest IP address';
      default:
        return mode;
    }
  }

  DnsConfig copyWith({
    List<String>? upstreamDns,
    List<String>? bootstrapDns,
    List<String>? fallbackDns,
    String? upstreamDnsFile,
    bool? protectionEnabled,
    int? ratelimit,
    int? ratelimitSubnetLenIpv4,
    int? ratelimitSubnetLenIpv6,
    List<String>? ratelimitWhitelist,
    String? blockingMode,
    String? blockingIpv4,
    String? blockingIpv6,
    int? blockedResponseTtl,
    DateTime? protectionDisabledUntil,
    bool? ednsCsEnabled,
    bool? ednsCsUseCustom,
    String? ednsCsCustomIp,
    bool? disableIpv6,
    bool? dnssecEnabled,
    int? cacheSize,
    int? cacheTtlMin,
    int? cacheTtlMax,
    bool? cacheEnabled,
    bool? cacheOptimistic,
    String? upstreamMode,
    bool? usePrivatePtrResolvers,
    bool? resolveClients,
    List<String>? localPtrUpstreams,
    int? upstreamTimeout,
  }) {
    return DnsConfig(
      upstreamDns: upstreamDns ?? this.upstreamDns,
      bootstrapDns: bootstrapDns ?? this.bootstrapDns,
      fallbackDns: fallbackDns ?? this.fallbackDns,
      upstreamDnsFile: upstreamDnsFile ?? this.upstreamDnsFile,
      protectionEnabled: protectionEnabled ?? this.protectionEnabled,
      ratelimit: ratelimit ?? this.ratelimit,
      ratelimitSubnetLenIpv4:
          ratelimitSubnetLenIpv4 ?? this.ratelimitSubnetLenIpv4,
      ratelimitSubnetLenIpv6:
          ratelimitSubnetLenIpv6 ?? this.ratelimitSubnetLenIpv6,
      ratelimitWhitelist: ratelimitWhitelist ?? this.ratelimitWhitelist,
      blockingMode: blockingMode ?? this.blockingMode,
      blockingIpv4: blockingIpv4 ?? this.blockingIpv4,
      blockingIpv6: blockingIpv6 ?? this.blockingIpv6,
      blockedResponseTtl: blockedResponseTtl ?? this.blockedResponseTtl,
      protectionDisabledUntil:
          protectionDisabledUntil ?? this.protectionDisabledUntil,
      ednsCsEnabled: ednsCsEnabled ?? this.ednsCsEnabled,
      ednsCsUseCustom: ednsCsUseCustom ?? this.ednsCsUseCustom,
      ednsCsCustomIp: ednsCsCustomIp ?? this.ednsCsCustomIp,
      disableIpv6: disableIpv6 ?? this.disableIpv6,
      dnssecEnabled: dnssecEnabled ?? this.dnssecEnabled,
      cacheSize: cacheSize ?? this.cacheSize,
      cacheTtlMin: cacheTtlMin ?? this.cacheTtlMin,
      cacheTtlMax: cacheTtlMax ?? this.cacheTtlMax,
      cacheEnabled: cacheEnabled ?? this.cacheEnabled,
      cacheOptimistic: cacheOptimistic ?? this.cacheOptimistic,
      upstreamMode: upstreamMode ?? this.upstreamMode,
      usePrivatePtrResolvers:
          usePrivatePtrResolvers ?? this.usePrivatePtrResolvers,
      resolveClients: resolveClients ?? this.resolveClients,
      localPtrUpstreams: localPtrUpstreams ?? this.localPtrUpstreams,
      upstreamTimeout: upstreamTimeout ?? this.upstreamTimeout,
      defaultLocalPtrUpstreams:
          defaultLocalPtrUpstreams ?? this.defaultLocalPtrUpstreams,
    );
  }

  factory DnsConfig.fromJson(Map<String, dynamic> json) {
    return DnsConfig(
      upstreamDns: asStringList(json['upstream_dns']),
      bootstrapDns: asStringList(json['bootstrap_dns']),
      fallbackDns: asStringList(json['fallback_dns']),
      upstreamDnsFile: asString(json['upstream_dns_file']),
      protectionEnabled: asBool(json['protection_enabled'], true),
      ratelimit: asInt(json['ratelimit'], 20),
      ratelimitSubnetLenIpv4: asInt(json['ratelimit_subnet_len_ipv4'], 24),
      ratelimitSubnetLenIpv6: asInt(json['ratelimit_subnet_len_ipv6'], 56),
      ratelimitWhitelist: asStringList(json['ratelimit_whitelist']),
      blockingMode: asString(json['blocking_mode'], 'default'),
      blockingIpv4: asString(json['blocking_ipv4']),
      blockingIpv6: asString(json['blocking_ipv6']),
      blockedResponseTtl: asInt(json['blocked_response_ttl'], 10),
      protectionDisabledUntil: asDate(json['protection_disabled_until']),
      ednsCsEnabled: asBool(json['edns_cs_enabled']),
      ednsCsUseCustom: asBool(json['edns_cs_use_custom']),
      ednsCsCustomIp: asString(json['edns_cs_custom_ip']),
      disableIpv6: asBool(json['disable_ipv6']),
      dnssecEnabled: asBool(json['dnssec_enabled']),
      cacheSize: asInt(json['cache_size'], 4194304),
      cacheTtlMin: asInt(json['cache_ttl_min']),
      cacheTtlMax: asInt(json['cache_ttl_max']),
      cacheEnabled: asBool(json['cache_enabled'], true),
      cacheOptimistic: asBool(json['cache_optimistic']),
      upstreamMode: _normalizeUpstreamMode(json['upstream_mode']),
      usePrivatePtrResolvers: asBool(json['use_private_ptr_resolvers'], true),
      resolveClients: asBool(json['resolve_clients'], true),
      localPtrUpstreams: asStringList(json['local_ptr_upstreams']),
      upstreamTimeout: asInt(json['upstream_timeout'], 10),
      defaultLocalPtrUpstreams:
          asStringList(json['default_local_ptr_upstreams']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'upstream_dns': upstreamDns,
      'bootstrap_dns': bootstrapDns,
      'fallback_dns': fallbackDns,
      'upstream_dns_file': upstreamDnsFile,
      'protection_enabled': protectionEnabled,
      'ratelimit': ratelimit,
      'ratelimit_subnet_len_ipv4': ratelimitSubnetLenIpv4,
      'ratelimit_subnet_len_ipv6': ratelimitSubnetLenIpv6,
      'ratelimit_whitelist': ratelimitWhitelist,
      'blocking_mode': blockingMode,
      'blocking_ipv4': blockingIpv4,
      'blocking_ipv6': blockingIpv6,
      'blocked_response_ttl': blockedResponseTtl,
      'edns_cs_enabled': ednsCsEnabled,
      'edns_cs_use_custom': ednsCsUseCustom,
      'edns_cs_custom_ip': ednsCsCustomIp,
      'disable_ipv6': disableIpv6,
      'dnssec_enabled': dnssecEnabled,
      'cache_size': cacheSize,
      'cache_ttl_min': cacheTtlMin,
      'cache_ttl_max': cacheTtlMax,
      'cache_enabled': cacheEnabled,
      'cache_optimistic': cacheOptimistic,
      'upstream_mode': effectiveUpstreamMode,
      'use_private_ptr_resolvers': usePrivatePtrResolvers,
      'resolve_clients': resolveClients,
      'local_ptr_upstreams': localPtrUpstreams,
      'upstream_timeout': upstreamTimeout,
    };
  }
}

class UpstreamTestRequest {
  const UpstreamTestRequest({
    required this.upstreamDns,
    required this.bootstrapDns,
    this.fallbackDns = const [],
    this.privateUpstream = const [],
  });

  final List<String> upstreamDns;
  final List<String> bootstrapDns;
  final List<String> fallbackDns;
  final List<String> privateUpstream;

  Map<String, dynamic> toJson() => {
        'upstream_dns': upstreamDns,
        'bootstrap_dns': bootstrapDns,
        'fallback_dns': fallbackDns,
        'private_upstream': privateUpstream,
      };
}
