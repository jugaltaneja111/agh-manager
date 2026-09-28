import 'json_utils.dart';

class TlsConfig {
  const TlsConfig({
    this.enabled = false,
    this.serverName = '',
    this.forceHttps = false,
    this.portHttps = 443,
    this.portDnsOverTls = 853,
    this.portDnsOverQuic = 784,
    this.certificateChain = '',
    this.privateKey = '',
    this.privateKeySaved = false,
    this.certificatePath = '',
    this.privateKeyPath = '',
    this.validCert = false,
    this.validChain = false,
    this.validKey = false,
    this.validPair = false,
    this.subject = '',
    this.issuer = '',
    this.notBefore,
    this.notAfter,
    this.dnsNames = const [],
    this.keyType = '',
    this.warningValidation = '',
    this.servePlainDns = true,
    this.portDnscrypt = 0,
    this.dnscryptConfigFile = '',
  });

  final bool enabled;
  final String serverName;
  final bool forceHttps;
  final int portHttps;
  final int portDnsOverTls;
  final int portDnsOverQuic;
  final String certificateChain;
  final String privateKey;
  final bool privateKeySaved;
  final String certificatePath;
  final String privateKeyPath;
  final bool validCert;
  final bool validChain;
  final bool validKey;
  final bool validPair;
  final String subject;
  final String issuer;
  final DateTime? notBefore;
  final DateTime? notAfter;
  final List<String> dnsNames;
  final String keyType;
  final String warningValidation;
  final bool servePlainDns;
  final int portDnscrypt;
  final String dnscryptConfigFile;

  bool get hasWarning => warningValidation.isNotEmpty;

  bool get isConfigured => enabled && (validPair || privateKeySaved);

  DateTime? get expiresSoon {
    final expiry = notAfter;
    if (expiry == null) return null;
    final remaining = expiry.difference(DateTime.now());
    return remaining.inDays <= 30 ? expiry : null;
  }

  TlsConfig copyWith({
    bool? enabled,
    String? serverName,
    bool? forceHttps,
    int? portHttps,
    int? portDnsOverTls,
    int? portDnsOverQuic,
    String? certificateChain,
    String? privateKey,
    String? certificatePath,
    String? privateKeyPath,
    bool? servePlainDns,
    int? portDnscrypt,
    String? dnscryptConfigFile,
  }) {
    return TlsConfig(
      enabled: enabled ?? this.enabled,
      serverName: serverName ?? this.serverName,
      forceHttps: forceHttps ?? this.forceHttps,
      portHttps: portHttps ?? this.portHttps,
      portDnsOverTls: portDnsOverTls ?? this.portDnsOverTls,
      portDnsOverQuic: portDnsOverQuic ?? this.portDnsOverQuic,
      certificateChain: certificateChain ?? this.certificateChain,
      privateKey: privateKey ?? this.privateKey,
      privateKeySaved: privateKeySaved,
      certificatePath: certificatePath ?? this.certificatePath,
      privateKeyPath: privateKeyPath ?? this.privateKeyPath,
      validCert: validCert,
      validChain: validChain,
      validKey: validKey,
      validPair: validPair,
      subject: subject,
      issuer: issuer,
      notBefore: notBefore,
      notAfter: notAfter,
      dnsNames: dnsNames,
      keyType: keyType,
      warningValidation: warningValidation,
      servePlainDns: servePlainDns ?? this.servePlainDns,
      portDnscrypt: portDnscrypt ?? this.portDnscrypt,
      dnscryptConfigFile: dnscryptConfigFile ?? this.dnscryptConfigFile,
    );
  }

  factory TlsConfig.fromJson(Map<String, dynamic> json) {
    return TlsConfig(
      enabled: asBool(json['enabled']),
      serverName: asString(json['server_name']),
      forceHttps: asBool(json['force_https']),
      portHttps: asInt(json['port_https'], 443),
      portDnsOverTls: asInt(json['port_dns_over_tls'], 853),
      portDnsOverQuic: asInt(json['port_dns_over_quic'], 784),
      certificateChain: asString(json['certificate_chain']),
      privateKey: asString(json['private_key']),
      privateKeySaved: asBool(json['private_key_saved']),
      certificatePath: asString(json['certificate_path']),
      privateKeyPath: asString(json['private_key_path']),
      validCert: asBool(json['valid_cert']),
      validChain: asBool(json['valid_chain']),
      validKey: asBool(json['valid_key']),
      validPair: asBool(json['valid_pair']),
      subject: asString(json['subject']),
      issuer: asString(json['issuer']),
      notBefore: asDate(json['not_before']),
      notAfter: asDate(json['not_after']),
      dnsNames: asStringList(json['dns_names']),
      keyType: asString(json['key_type']),
      warningValidation: asString(json['warning_validation']),
      servePlainDns: asBool(json['serve_plain_dns'], true),
      portDnscrypt: asInt(json['port_dnscrypt']),
      dnscryptConfigFile: asString(json['dnscrypt_config_file']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'enabled': enabled,
      'server_name': serverName,
      'force_https': forceHttps,
      'port_https': portHttps,
      'port_dns_over_tls': portDnsOverTls,
      'port_dns_over_quic': portDnsOverQuic,
      'certificate_chain': certificateChain,
      'private_key': privateKey,
      'private_key_saved': privateKeySaved,
      'certificate_path': certificatePath,
      'private_key_path': privateKeyPath,
      'serve_plain_dns': servePlainDns,
      'port_dnscrypt': portDnscrypt,
      'dnscrypt_config_file': dnscryptConfigFile,
    };
  }
}
