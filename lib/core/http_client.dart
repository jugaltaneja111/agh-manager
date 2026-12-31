import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';

import 'errors.dart';

const Duration kConnectTimeout = Duration(seconds: 5);
const Duration kReceiveTimeout = Duration(seconds: 30);
const String kControlPrefix = '/control';
const String kUserAgent = 'AGHManager';

String controlPath(String path) {
  if (path.startsWith(kControlPrefix)) return path;
  if (path.isEmpty || path == '/') return kControlPrefix;
  return path.startsWith('/')
      ? '$kControlPrefix$path'
      : '$kControlPrefix/$path';
}

/// Formats [host] for a URL authority. IPv6 literals need square brackets;
/// [Uri.host] strips them.
String formatHostForUrl(String host) {
  if (host.contains(':') && !host.startsWith('[')) {
    return '[$host]';
  }
  return host;
}

String normalizeBaseUrl(String input) {
  var value = input.trim();
  if (value.isEmpty) return '';
  if (!value.contains('://')) {
    value = 'http://$value';
  }
  final uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) return '';
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return '';
  final buffer = StringBuffer('$scheme://${formatHostForUrl(uri.host)}');
  if (uri.hasPort) {
    buffer.write(':${uri.port}');
  }
  var path = uri.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  if (path.toLowerCase().endsWith(kControlPrefix)) {
    path = path.substring(0, path.length - kControlPrefix.length);
  }
  if (path.isNotEmpty && !path.startsWith('/')) {
    path = '/$path';
  }
  buffer.write(path);
  return buffer.toString();
}

/// True when [host] is loopback, link-local, unique-local, RFC1918, or a
/// local DNS name such as `nas.local`.
bool isLocalServerHost(String host) {
  var value = host.trim().toLowerCase();
  if (value.startsWith('[') && value.endsWith(']')) {
    value = value.substring(1, value.length - 1);
  }
  if (value.isEmpty) return false;
  if (value == 'localhost' || value.endsWith('.localhost')) return true;
  if (value.endsWith('.local') ||
      value.endsWith('.lan') ||
      value.endsWith('.home') ||
      value.endsWith('.internal')) {
    return true;
  }

  final address = InternetAddress.tryParse(value);
  if (address == null) return false;
  if (address.isLoopback || address.isLinkLocal) return true;

  final bytes = address.rawAddress;
  if (address.type == InternetAddressType.IPv4 && bytes.length == 4) {
    if (bytes[0] == 10) return true;
    if (bytes[0] == 192 && bytes[1] == 168) return true;
    if (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31) return true;
    if (bytes[0] == 127) return true;
    return false;
  }
  if (address.type == InternetAddressType.IPv6 && bytes.length == 16) {
    // Unique local addresses fc00::/7
    if ((bytes[0] & 0xfe) == 0xfc) return true;
  }
  return false;
}

/// Plain HTTP to a host that is not on the local network.
bool isCleartextNonLocalUrl(String baseUrl) {
  final uri = Uri.tryParse(baseUrl);
  if (uri == null) return false;
  if (uri.scheme.toLowerCase() != 'http') return false;
  return !isLocalServerHost(uri.host);
}

String normalizeCertificateFingerprint(String value) {
  return value.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toLowerCase();
}

String formatCertificateFingerprint(String sha256Hex) {
  final hex = normalizeCertificateFingerprint(sha256Hex);
  final parts = <String>[];
  for (var i = 0; i + 1 < hex.length; i += 2) {
    parts.add(hex.substring(i, i + 2).toUpperCase());
  }
  return parts.join(':');
}

String certificateSha256Hex(X509Certificate cert) {
  return sha256.convert(cert.der).toString();
}

class PresentedCertificate {
  const PresentedCertificate({
    required this.sha256Hex,
    required this.subject,
    required this.issuer,
    required this.trustedBySystem,
  });

  final String sha256Hex;
  final String subject;
  final String issuer;
  final bool trustedBySystem;

  String get formattedFingerprint => formatCertificateFingerprint(sha256Hex);
}

/// Opens a TLS connection and returns the certificate the server presented.
/// Used for trust-on-first-use; the caller must still ask the user to confirm.
Future<PresentedCertificate> probePresentedCertificate(String baseUrl) async {
  final uri = Uri.parse(baseUrl);
  if (uri.scheme.toLowerCase() != 'https') {
    throw const AppError(
      AppErrorKind.validation,
      'Certificate pinning is only used with HTTPS addresses.',
    );
  }
  final client = HttpClient();
  client.connectionTimeout = kConnectTimeout;
  X509Certificate? presented;
  var trustedBySystem = true;
  client.badCertificateCallback = (cert, host, port) {
    presented = cert;
    trustedBySystem = false;
    // Accept only long enough to read the certificate for the confirmation UI.
    return true;
  };
  try {
    final request = await client.getUrl(uri);
    final response = await request.close().timeout(kReceiveTimeout);
    presented ??= response.certificate;
    await response.drain<void>();
  } on HandshakeException {
    // The callback should already have captured the certificate.
  } finally {
    client.close(force: true);
  }
  final cert = presented;
  if (cert == null) {
    throw const AppError(
      AppErrorKind.tls,
      'The server did not present a TLS certificate.',
    );
  }
  return PresentedCertificate(
    sha256Hex: certificateSha256Hex(cert),
    subject: cert.subject,
    issuer: cert.issuer,
    trustedBySystem: trustedBySystem,
  );
}

AppError mapError(Object error) {
  if (error is AppError) return error;
  if (error is DioException) return AppError.fromDio(error);
  return AppError(AppErrorKind.unknown, error.toString());
}

class BasicAuthInterceptor extends Interceptor {
  BasicAuthInterceptor({required this.username, required this.password});

  final String username;
  final String password;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final credentials = base64Encode(utf8.encode('$username:$password'));
    options.headers['Authorization'] = 'Basic $credentials';
    handler.next(options);
  }
}

class RedactingLogInterceptor extends Interceptor {
  RedactingLogInterceptor({this.enabled = kDebugMode});

  final bool enabled;

  static const String _name = 'agh.http';

  void _log(String message) {
    if (!enabled) return;
    developer.log(message, name: _name);
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _log('-> ${options.method} ${options.uri}');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _log(
      '<- ${response.statusCode} ${response.requestOptions.method} '
      '${response.requestOptions.uri}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _log(
      '!! ${err.type.name} ${err.requestOptions.method} '
      '${err.requestOptions.uri} ${err.response?.statusCode ?? ''}',
    );
    handler.next(err);
  }
}

Dio createDio({
  required String baseUrl,
  required String username,
  required String password,
  String? pinnedCertificateSha256,
  Duration connectTimeout = kConnectTimeout,
  Duration receiveTimeout = kReceiveTimeout,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      sendTimeout: connectTimeout,
      responseType: ResponseType.json,
      // No global Content-Type: AdGuard Home answers 415 to a bodyless POST
      // (cache_clear, parental/enable, ...) that claims a JSON body. dio adds
      // application/json itself whenever a request has a Map/List body.
      headers: const {
        Headers.acceptHeader: 'application/json',
        'User-Agent': kUserAgent,
      },
    ),
  );

  dio.interceptors.add(
    BasicAuthInterceptor(username: username, password: password),
  );
  dio.interceptors.add(RedactingLogInterceptor());

  final pin = pinnedCertificateSha256 == null
      ? ''
      : normalizeCertificateFingerprint(pinnedCertificateSha256);
  if (pin.isNotEmpty) {
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.connectionTimeout = connectTimeout;
        client.badCertificateCallback =
            (X509Certificate cert, String host, int port) {
              return certificateSha256Hex(cert) == pin;
            };
        return client;
      },
    );
  }

  return dio;
}
