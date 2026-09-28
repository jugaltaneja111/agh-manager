import 'dart:io';

import 'package:dio/dio.dart';

enum AppErrorKind {
  auth,
  forbidden,
  unsupported,
  validation,
  rateLimited,
  server,
  network,
  timeout,
  tls,
  cancelled,
  unknown,
}

class AppError implements Exception {
  const AppError(this.kind, this.message, {this.statusCode, this.cause});

  final AppErrorKind kind;
  final String message;
  final int? statusCode;
  final Object? cause;

  bool get isUnsupported => kind == AppErrorKind.unsupported;
  bool get isAuthFailure => kind == AppErrorKind.auth;
  bool get isOffline =>
      kind == AppErrorKind.network || kind == AppErrorKind.timeout;
  bool get isRetryable =>
      kind == AppErrorKind.network ||
      kind == AppErrorKind.timeout ||
      kind == AppErrorKind.server;

  String get title {
    switch (kind) {
      case AppErrorKind.auth:
        return 'Authentication failed';
      case AppErrorKind.forbidden:
        return 'Not allowed';
      case AppErrorKind.unsupported:
        return 'Not supported';
      case AppErrorKind.validation:
        return 'Invalid request';
      case AppErrorKind.rateLimited:
        return 'Too many requests';
      case AppErrorKind.server:
        return 'Server error';
      case AppErrorKind.network:
        return 'Cannot reach server';
      case AppErrorKind.timeout:
        return 'Request timed out';
      case AppErrorKind.tls:
        return 'TLS problem';
      case AppErrorKind.cancelled:
        return 'Cancelled';
      case AppErrorKind.unknown:
        return 'Something went wrong';
    }
  }

  static AppError noServerSelected() => const AppError(
        AppErrorKind.unknown,
        'No server is selected. Add or pick a server profile first.',
      );

  factory AppError.fromDio(DioException exception) {
    final response = exception.response;
    final status = response?.statusCode;
    final serverMessage = _serverMessage(response?.data);

    switch (exception.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return AppError(
          AppErrorKind.timeout,
          'The server did not respond in time.',
          statusCode: status,
          cause: exception,
        );
      case DioExceptionType.badCertificate:
        return AppError(
          AppErrorKind.tls,
          'The server certificate could not be verified. Enable "Allow invalid certificate" for this profile if it is expected.',
          statusCode: status,
          cause: exception,
        );
      case DioExceptionType.connectionError:
        return AppError(
          AppErrorKind.network,
          'Could not connect to the server. Check the address, the port and your network.',
          statusCode: status,
          cause: exception,
        );
      case DioExceptionType.cancel:
        return AppError(
          AppErrorKind.cancelled,
          'The request was cancelled.',
          cause: exception,
        );
      case DioExceptionType.badResponse:
        return AppError.fromStatus(status ?? 0, serverMessage, exception);
      case DioExceptionType.unknown:
        final cause = exception.error;
        if (cause is HandshakeException ||
            cause is TlsException ||
            cause is CertificateException) {
          return AppError(
            AppErrorKind.tls,
            'The TLS handshake failed. Enable "Allow invalid certificate" for this profile if the server uses a self-signed certificate.',
            statusCode: status,
            cause: exception,
          );
        }
        if (cause is SocketException) {
          return AppError(
            AppErrorKind.network,
            'Could not connect to the server. Check the address, the port and your network.',
            statusCode: status,
            cause: exception,
          );
        }
        return AppError(
          AppErrorKind.unknown,
          serverMessage ?? exception.message ?? 'Unexpected error.',
          statusCode: status,
          cause: exception,
        );
    }
  }

  factory AppError.fromStatus(int status, String? serverMessage,
      [Object? cause]) {
    if (status == 400 || status == 422) {
      return AppError(
        AppErrorKind.validation,
        serverMessage ?? 'The server rejected the request.',
        statusCode: status,
        cause: cause,
      );
    }
    if (status == 401) {
      return AppError(
        AppErrorKind.auth,
        'Invalid username or password.',
        statusCode: status,
        cause: cause,
      );
    }
    if (status == 403) {
      return AppError(
        AppErrorKind.forbidden,
        serverMessage ?? 'This server refuses the request.',
        statusCode: status,
        cause: cause,
      );
    }
    if (status == 404) {
      return AppError(
        AppErrorKind.unsupported,
        serverMessage ??
            'This endpoint does not exist on the server. The feature is disabled.',
        statusCode: status,
        cause: cause,
      );
    }
    if (status == 429) {
      return AppError(
        AppErrorKind.rateLimited,
        serverMessage ??
            'The server is rate limiting this action. Wait a moment and try again.',
        statusCode: status,
        cause: cause,
      );
    }
    if (status == 501) {
      return AppError(
        AppErrorKind.unsupported,
        serverMessage ??
            'This feature is not available on this server or platform.',
        statusCode: status,
        cause: cause,
      );
    }
    if (status >= 500) {
      return AppError(
        AppErrorKind.server,
        serverMessage ?? 'The server reported an internal error.',
        statusCode: status,
        cause: cause,
      );
    }
    return AppError(
      AppErrorKind.unknown,
      serverMessage ?? 'Unexpected server response (HTTP $status).',
      statusCode: status,
      cause: cause,
    );
  }

  static String? _serverMessage(Object? data) {
    if (data is Map) {
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message.trim();
      }
    }
    if (data is String && data.trim().isNotEmpty && data.length < 500) {
      return data.trim();
    }
    return null;
  }

  @override
  String toString() => 'AppError(${kind.name}, status: $statusCode, $message)';
}
