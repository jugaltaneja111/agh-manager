import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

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

String normalizeBaseUrl(String input) {
  var value = input.trim();
  if (value.isEmpty) return '';
  if (!value.contains('://')) {
    value = 'http://$value';
  }
  final uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) return '';
  final scheme = uri.scheme.isEmpty ? 'http' : uri.scheme;
  final buffer = StringBuffer('$scheme://${uri.host}');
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
      Response<dynamic> response, ResponseInterceptorHandler handler) {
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
  bool allowBadCertificate = false,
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

  if (allowBadCertificate) {
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.connectionTimeout = connectTimeout;
        client.badCertificateCallback =
            (X509Certificate cert, String host, int port) => true;
        return client;
      },
    );
  }

  return dio;
}
