import 'json_utils.dart';

class ServerProfile {
  const ServerProfile({
    required this.id,
    required this.name,
    required this.baseUrl,
    this.username = '',
    this.allowBadCertificate = false,
    this.pinnedCertificateSha256,
    this.lastConnectedAt,
    this.lastVersion,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String username;

  /// Legacy flag from the blanket "accept any invalid certificate" option.
  /// Connections ignore it; a profile must pin [pinnedCertificateSha256].
  final bool allowBadCertificate;
  final String? pinnedCertificateSha256;
  final DateTime? lastConnectedAt;
  final String? lastVersion;

  String get host {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || uri.host.isEmpty) return baseUrl;
    return uri.host;
  }

  int? get port {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || !uri.hasPort) return null;
    return uri.port;
  }

  bool get isHttps => baseUrl.startsWith('https://');

  bool get hasPinnedCertificate =>
      pinnedCertificateSha256 != null &&
      pinnedCertificateSha256!.trim().isNotEmpty;

  bool get hasPathPrefix {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null) return false;
    final path = uri.path;
    return path.isNotEmpty && path != '/';
  }

  String get subtitle {
    final buffer = StringBuffer(host);
    final value = port;
    if (value != null) buffer.write(':$value');
    if (username.isNotEmpty) buffer.write(' · $username');
    return buffer.toString();
  }

  /// Fields that change the HTTP client: address, user, and TLS pin.
  ConnectionIdentity get connectionIdentity => ConnectionIdentity(
    id: id,
    baseUrl: baseUrl,
    username: username,
    pinnedCertificateSha256: pinnedCertificateSha256,
  );

  ServerProfile copyWith({
    String? name,
    String? baseUrl,
    String? username,
    bool? allowBadCertificate,
    String? pinnedCertificateSha256,
    bool clearPinnedCertificate = false,
    DateTime? lastConnectedAt,
    String? lastVersion,
  }) {
    return ServerProfile(
      id: id,
      name: name ?? this.name,
      baseUrl: baseUrl ?? this.baseUrl,
      username: username ?? this.username,
      allowBadCertificate: allowBadCertificate ?? this.allowBadCertificate,
      pinnedCertificateSha256: clearPinnedCertificate
          ? null
          : (pinnedCertificateSha256 ?? this.pinnedCertificateSha256),
      lastConnectedAt: lastConnectedAt ?? this.lastConnectedAt,
      lastVersion: lastVersion ?? this.lastVersion,
    );
  }

  factory ServerProfile.fromJson(Map<String, dynamic> json) {
    return ServerProfile(
      id: asString(json['id']),
      name: asString(json['name']),
      baseUrl: asString(json['baseUrl']),
      username: asString(json['username']),
      allowBadCertificate: asBool(json['allowBadCertificate']),
      pinnedCertificateSha256: asStringOrNull(json['pinnedCertificateSha256']),
      lastConnectedAt: asDate(json['lastConnectedAt']),
      lastVersion: asStringOrNull(json['lastVersion']),
    );
  }

  Map<String, dynamic> toJson() => pruneNulls({
    'id': id,
    'name': name,
    'baseUrl': baseUrl,
    'username': username,
    'allowBadCertificate': allowBadCertificate,
    'pinnedCertificateSha256': pinnedCertificateSha256,
    'lastConnectedAt': lastConnectedAt?.toIso8601String(),
    'lastVersion': lastVersion,
  });

  static String newId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);
}

class ConnectionIdentity {
  const ConnectionIdentity({
    required this.id,
    required this.baseUrl,
    required this.username,
    this.pinnedCertificateSha256,
  });

  final String id;
  final String baseUrl;
  final String username;
  final String? pinnedCertificateSha256;

  @override
  bool operator ==(Object other) {
    return other is ConnectionIdentity &&
        other.id == id &&
        other.baseUrl == baseUrl &&
        other.username == username &&
        other.pinnedCertificateSha256 == pinnedCertificateSha256;
  }

  @override
  int get hashCode =>
      Object.hash(id, baseUrl, username, pinnedCertificateSha256);
}

class ConnectionCheckResult {
  const ConnectionCheckResult({
    required this.version,
    required this.protectionEnabled,
    required this.running,
    required this.dhcpAvailable,
    this.startTime,
    this.responseTime,
  });

  final String version;
  final bool protectionEnabled;
  final bool running;
  final bool dhcpAvailable;
  final DateTime? startTime;
  final Duration? responseTime;
}
