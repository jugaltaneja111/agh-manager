import 'json_utils.dart';

class ServerStatus {
  const ServerStatus({
    required this.dnsAddresses,
    required this.dnsPort,
    required this.httpPort,
    required this.protectionEnabled,
    required this.protectionDisabledDuration,
    required this.dhcpAvailable,
    required this.running,
    required this.version,
    required this.language,
    this.startTime,
  });

  final List<String> dnsAddresses;
  final int dnsPort;
  final int httpPort;
  final bool protectionEnabled;
  final int protectionDisabledDuration;
  final bool dhcpAvailable;
  final bool running;
  final String version;
  final String language;
  final DateTime? startTime;

  bool get protectionPaused =>
      !protectionEnabled && protectionDisabledDuration > 0;

  ServerStatus copyWith({bool? protectionEnabled}) {
    return ServerStatus(
      dnsAddresses: dnsAddresses,
      dnsPort: dnsPort,
      httpPort: httpPort,
      protectionEnabled: protectionEnabled ?? this.protectionEnabled,
      protectionDisabledDuration: protectionDisabledDuration,
      dhcpAvailable: dhcpAvailable,
      running: running,
      version: version,
      language: language,
      startTime: startTime,
    );
  }

  factory ServerStatus.fromJson(Map<String, dynamic> json) {
    return ServerStatus(
      dnsAddresses: asStringList(json['dns_addresses']),
      dnsPort: asInt(json['dns_port'], 53),
      httpPort: asInt(json['http_port'], 80),
      protectionEnabled: asBool(json['protection_enabled'], true),
      protectionDisabledDuration:
          asInt(json['protection_disabled_duration']),
      dhcpAvailable: asBool(json['dhcp_available']),
      running: asBool(json['running'], true),
      version: asString(json['version'], 'unknown'),
      language: asString(json['language'], 'en'),
      startTime: asDate(json['start_time']),
    );
  }
}

class SetProtectionRequest {
  const SetProtectionRequest({required this.enabled, this.duration});

  final bool enabled;

  final int? duration;

  Map<String, dynamic> toJson() => pruneNulls({
        'enabled': enabled,
        'duration': duration,
      });

  static const List<int> pauseDurations = [
    10000,
    30000,
    60000,
    300000,
    600000,
    1800000,
    3600000,
    43200000,
    86400000,
  ];

  static String describePause(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    if (seconds < 60) return '$seconds seconds';
    final minutes = seconds ~/ 60;
    if (minutes < 60) return '$minutes minutes';
    final hours = minutes ~/ 60;
    if (hours < 24) return '$hours hours';
    return '${hours ~/ 24} days';
  }
}
