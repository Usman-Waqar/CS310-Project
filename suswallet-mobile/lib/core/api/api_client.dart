import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/session_storage.dart';
import 'api_config.dart';
import 'api_exception.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(ref.watch(sessionStorageProvider));
  ref.onDispose(client.close);
  return client;
});

/// Why a signed-in student was sent back to the Login screen.
enum SessionEndReason {
  /// The student tapped Log Out.
  loggedOut,

  /// The server rejected the saved token (`401`), e.g. it was revoked.
  expired,

  /// The server reported `403 ACCOUNT_INACTIVE` for an active session.
  inactive,
}

/// Thin wrapper around Dio that attaches the Sanctum bearer token, asks for
/// JSON, and converts every failure into an [ApiException].
class ApiClient {
  ApiClient(this._storage, {Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: ApiConfig.baseUrl,
                connectTimeout: ApiConfig.connectTimeout,
                receiveTimeout: ApiConfig.receiveTimeout,
                // Not supported on the web for requests without a body.
                sendTimeout: kIsWeb ? null : ApiConfig.sendTimeout,
                headers: const {'Accept': 'application/json'},
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _storage.token;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final reason = _sessionEndReason(error);
          // A late answer to the previous student's request must not log out
          // the one who is signed in now.
          final isCurrentSession =
              error.requestOptions.headers['Authorization'] ==
                  'Bearer ${_storage.token}';
          if (reason != null && isCurrentSession) {
            onSessionRevoked?.call(reason);
          }
          handler.next(error);
        },
      ),
    );
  }

  final SessionStorage _storage;
  final Dio _dio;

  /// Called when the server ends the session: `401` for an expired or revoked
  /// token, or `403 ACCOUNT_INACTIVE`. The session controller uses this to
  /// return to Login.
  void Function(SessionEndReason reason)? onSessionRevoked;

  /// Login and logout are excluded: a wrong password is not an expired
  /// session, and logging out with an already revoked token is still a
  /// normal logout.
  static SessionEndReason? _sessionEndReason(DioException error) {
    final path = error.requestOptions.path;
    if (path.contains('/auth/login') || path.contains('/auth/logout')) {
      return null;
    }
    final response = error.response;
    final body = response?.data;
    final errorCode = body is Map ? body['error_code']?.toString() : null;
    return switch (response?.statusCode) {
      401 => SessionEndReason.expired,
      403 when errorCode == 'ACCOUNT_INACTIVE' => SessionEndReason.inactive,
      _ => null,
    };
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) =>
      _send(() => _dio.get<dynamic>(path, queryParameters: query));

  /// Gives up after [timeout] in total, if one is given.
  Future<Map<String, dynamic>> post(
    String path, {
    Object? data,
    Duration? timeout,
  }) async {
    final cancelToken = CancelToken();
    final timer = timeout == null ? null : Timer(timeout, cancelToken.cancel);
    try {
      return await _send(
        () => _dio.post<dynamic>(path, data: data, cancelToken: cancelToken),
      );
    } finally {
      timer?.cancel();
    }
  }

  Future<Map<String, dynamic>> put(String path, {Object? data}) =>
      _send(() => _dio.put<dynamic>(path, data: data));

  Future<Map<String, dynamic>> patch(String path, {Object? data}) =>
      _send(() => _dio.patch<dynamic>(path, data: data));

  Future<Map<String, dynamic>> delete(String path) =>
      _send(() => _dio.delete<dynamic>(path));

  /// File uploads. Dio sets the multipart `Content-Type` and boundary itself.
  Future<Map<String, dynamic>> postMultipart(String path, FormData formData) =>
      _send(() => _dio.post<dynamic>(path, data: formData));

  Future<Map<String, dynamic>> _send(
    Future<Response<dynamic>> Function() request,
  ) async {
    try {
      final response = await request();
      final body = response.data;
      if (body is Map<String, dynamic>) return body;
      if (body is Map) return Map<String, dynamic>.from(body);
      return <String, dynamic>{};
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  void close() => _dio.close();
}
