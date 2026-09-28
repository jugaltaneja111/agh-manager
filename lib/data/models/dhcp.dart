import 'json_utils.dart';

class DhcpConfigV4 {
  const DhcpConfigV4({
    this.gatewayIp = '',
    this.subnetMask = '',
    this.rangeStart = '',
    this.rangeEnd = '',
    this.leaseDuration = 86400,
  });

  final String gatewayIp;
  final String subnetMask;
  final String rangeStart;
  final String rangeEnd;
  final int leaseDuration;

  DhcpConfigV4 copyWith({
    String? gatewayIp,
    String? subnetMask,
    String? rangeStart,
    String? rangeEnd,
    int? leaseDuration,
  }) {
    return DhcpConfigV4(
      gatewayIp: gatewayIp ?? this.gatewayIp,
      subnetMask: subnetMask ?? this.subnetMask,
      rangeStart: rangeStart ?? this.rangeStart,
      rangeEnd: rangeEnd ?? this.rangeEnd,
      leaseDuration: leaseDuration ?? this.leaseDuration,
    );
  }

  factory DhcpConfigV4.fromJson(Map<String, dynamic> json) {
    return DhcpConfigV4(
      gatewayIp: asString(json['gateway_ip']),
      subnetMask: asString(json['subnet_mask']),
      rangeStart: asString(json['range_start']),
      rangeEnd: asString(json['range_end']),
      leaseDuration: asInt(json['lease_duration'], 86400),
    );
  }

  Map<String, dynamic> toJson() => {
        'gateway_ip': gatewayIp,
        'subnet_mask': subnetMask,
        'range_start': rangeStart,
        'range_end': rangeEnd,
        'lease_duration': leaseDuration,
      };
}

class DhcpConfigV6 {
  const DhcpConfigV6({this.rangeStart = '', this.leaseDuration = 86400});

  final String rangeStart;
  final int leaseDuration;

  DhcpConfigV6 copyWith({String? rangeStart, int? leaseDuration}) {
    return DhcpConfigV6(
      rangeStart: rangeStart ?? this.rangeStart,
      leaseDuration: leaseDuration ?? this.leaseDuration,
    );
  }

  factory DhcpConfigV6.fromJson(Map<String, dynamic> json) {
    return DhcpConfigV6(
      rangeStart: asString(json['range_start']),
      leaseDuration: asInt(json['lease_duration'], 86400),
    );
  }

  Map<String, dynamic> toJson() => {
        'range_start': rangeStart,
        'lease_duration': leaseDuration,
      };
}

class DhcpLease {
  const DhcpLease({
    this.mac = '',
    this.ip = '',
    this.hostname = '',
    this.expires,
  });

  final String mac;
  final String ip;
  final String hostname;
  final DateTime? expires;

  factory DhcpLease.fromJson(Map<String, dynamic> json) {
    return DhcpLease(
      mac: asString(json['mac']),
      ip: asString(json['ip']),
      hostname: asString(json['hostname']),
      expires: asDate(json['expires']),
    );
  }
}

class DhcpStaticLease {
  const DhcpStaticLease({
    this.mac = '',
    this.ip = '',
    this.hostname = '',
  });

  final String mac;
  final String ip;
  final String hostname;

  DhcpStaticLease copyWith({String? mac, String? ip, String? hostname}) {
    return DhcpStaticLease(
      mac: mac ?? this.mac,
      ip: ip ?? this.ip,
      hostname: hostname ?? this.hostname,
    );
  }

  factory DhcpStaticLease.fromJson(Map<String, dynamic> json) {
    return DhcpStaticLease(
      mac: asString(json['mac']),
      ip: asString(json['ip']),
      hostname: asString(json['hostname']),
    );
  }

  Map<String, dynamic> toJson() => {
        'mac': mac,
        'ip': ip,
        'hostname': hostname,
      };
}

class DhcpConfig {
  const DhcpConfig({
    this.enabled = false,
    this.interfaceName = '',
    this.v4 = const DhcpConfigV4(),
    this.v6 = const DhcpConfigV6(),
  });

  final bool enabled;
  final String interfaceName;
  final DhcpConfigV4 v4;
  final DhcpConfigV6 v6;

  DhcpConfig copyWith({
    bool? enabled,
    String? interfaceName,
    DhcpConfigV4? v4,
    DhcpConfigV6? v6,
  }) {
    return DhcpConfig(
      enabled: enabled ?? this.enabled,
      interfaceName: interfaceName ?? this.interfaceName,
      v4: v4 ?? this.v4,
      v6: v6 ?? this.v6,
    );
  }

  factory DhcpConfig.fromJson(Map<String, dynamic> json) {
    return DhcpConfig(
      enabled: asBool(json['enabled']),
      interfaceName: asString(json['interface_name']),
      v4: DhcpConfigV4.fromJson(asMap(json['v4'])),
      v6: DhcpConfigV6.fromJson(asMap(json['v6'])),
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'interface_name': interfaceName,
        'v4': v4.toJson(),
        'v6': v6.toJson(),
      };
}

class DhcpStatus {
  const DhcpStatus({
    this.enabled = false,
    this.interfaceName = '',
    this.v4 = const DhcpConfigV4(),
    this.v6 = const DhcpConfigV6(),
    this.leases = const [],
    this.staticLeases = const [],
  });

  final bool enabled;
  final String interfaceName;
  final DhcpConfigV4 v4;
  final DhcpConfigV6 v6;
  final List<DhcpLease> leases;
  final List<DhcpStaticLease> staticLeases;

  DhcpConfig get config => DhcpConfig(
        enabled: enabled,
        interfaceName: interfaceName,
        v4: v4,
        v6: v6,
      );

  factory DhcpStatus.fromJson(Map<String, dynamic> json) {
    return DhcpStatus(
      enabled: asBool(json['enabled']),
      interfaceName: asString(json['interface_name']),
      v4: DhcpConfigV4.fromJson(asMap(json['v4'])),
      v6: DhcpConfigV6.fromJson(asMap(json['v6'])),
      leases: asList(json['leases'])
          .map((element) => DhcpLease.fromJson(asMap(element)))
          .toList(growable: false),
      staticLeases: asList(json['static_leases'])
          .map((element) => DhcpStaticLease.fromJson(asMap(element)))
          .toList(growable: false),
    );
  }
}

class DhcpInterface {
  const DhcpInterface({
    this.name = '',
    this.flags = '',
    this.gatewayIp = '',
    this.hardwareAddress = '',
    this.ipv4Addresses = const [],
    this.ipv6Addresses = const [],
  });

  final String name;
  final String flags;
  final String gatewayIp;
  final String hardwareAddress;
  final List<String> ipv4Addresses;
  final List<String> ipv6Addresses;

  factory DhcpInterface.fromJson(Map<String, dynamic> json) {
    return DhcpInterface(
      name: asString(json['name']),
      flags: asString(json['flags']),
      gatewayIp: asString(json['gateway_ip']),
      hardwareAddress: asString(json['hardware_address']),
      ipv4Addresses: asStringList(json['ipv4_addresses']),
      ipv6Addresses: asStringList(json['ipv6_addresses']),
    );
  }
}

class DhcpFindActiveRequest {
  const DhcpFindActiveRequest(this.interfaceName);

  final String interfaceName;

  Map<String, dynamic> toJson() => {'interface': interfaceName};
}

class DhcpSearchResultOtherServer {
  const DhcpSearchResultOtherServer({this.found = '', this.error = ''});

  final String found;
  final String error;

  factory DhcpSearchResultOtherServer.fromJson(Map<String, dynamic> json) {
    return DhcpSearchResultOtherServer(
      found: asString(json['found']),
      error: asString(json['error']),
    );
  }
}

class DhcpSearchResultStaticIp {
  const DhcpSearchResultStaticIp({this.static = '', this.ip = ''});

  final String static;
  final String ip;

  factory DhcpSearchResultStaticIp.fromJson(Map<String, dynamic> json) {
    return DhcpSearchResultStaticIp(
      static: asString(json['static']),
      ip: asString(json['ip']),
    );
  }
}

class DhcpSearchV4 {
  const DhcpSearchV4({this.otherServer, this.staticIp});

  final DhcpSearchResultOtherServer? otherServer;
  final DhcpSearchResultStaticIp? staticIp;

  factory DhcpSearchV4.fromJson(Map<String, dynamic> json) {
    return DhcpSearchV4(
      otherServer: json['other_server'] == null
          ? null
          : DhcpSearchResultOtherServer.fromJson(asMap(json['other_server'])),
      staticIp: json['static_ip'] == null
          ? null
          : DhcpSearchResultStaticIp.fromJson(asMap(json['static_ip'])),
    );
  }
}

class DhcpSearchV6 {
  const DhcpSearchV6({this.otherServer});

  final DhcpSearchResultOtherServer? otherServer;

  factory DhcpSearchV6.fromJson(Map<String, dynamic> json) {
    return DhcpSearchV6(
      otherServer: json['other_server'] == null
          ? null
          : DhcpSearchResultOtherServer.fromJson(asMap(json['other_server'])),
    );
  }
}

class DhcpSearchResult {
  const DhcpSearchResult({this.v4, this.v6});

  final DhcpSearchV4? v4;
  final DhcpSearchV6? v6;

  factory DhcpSearchResult.fromJson(Map<String, dynamic> json) {
    return DhcpSearchResult(
      v4: json['v4'] == null ? null : DhcpSearchV4.fromJson(asMap(json['v4'])),
      v6: json['v6'] == null ? null : DhcpSearchV6.fromJson(asMap(json['v6'])),
    );
  }
}
