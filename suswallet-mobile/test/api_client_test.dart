import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suswallet_mobile/core/api/api_client.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/core/storage/session_storage.dart';

import 'fake_server.dart';

/// A server that accepts the connection but never answers.
class _SilentServer implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      Completer<ResponseBody>().future;

  @override
  void close({bool force = false}) {}
}

void main() {
  late FakeServer server;
  late ApiClient client;
  late List<SessionEndReason> revoked;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'suswallet.auth_token': 'token'});
    final storage = SessionStorage(await SharedPreferences.getInstance());
    server = FakeServer();
    client = ApiClient(
      storage,
      dio: Dio(BaseOptions(baseUrl: 'http://test/api/v1'))
        ..httpClientAdapter = server,
    );
    revoked = [];
    client.onSessionRevoked = revoked.add;
  });

  Future<ApiException> failWith(
    String path,
    int status, [
    Map<String, dynamic> body = const {'message': 'Unauthenticated.'},
  ]) async {
    server
      ..status = status
      ..body = body;
    try {
      await client.post(path);
    } on ApiException catch (error) {
      return error;
    }
    throw StateError('Expected an ApiException');
  }

  test('401 on a normal request ends the session as expired', () async {
    final error = await failWith('/wallets', 401);
    expect(revoked, [SessionEndReason.expired]);
    expect(error.statusCode, 401);
  });

  test('403 ACCOUNT_INACTIVE ends the session as inactive', () async {
    final error = await failWith('/transactions/deposit', 403, {
      'error_code': 'ACCOUNT_INACTIVE',
      'message': 'Your SUCard account is currently inactive.',
    });
    expect(revoked, [SessionEndReason.inactive]);
    expect(error.message, 'Your SUCard account is currently inactive.');
  });

  test('other errors keep the session', () async {
    await failWith('/transactions/tap', 403, {
      'error_code': 'SOMETHING_ELSE',
      'message': 'Not allowed.',
    });
    await failWith('/payment-cards', 422, {'message': 'Invalid.'});
    await failWith('/wallets', 500, {'message': 'Server error.'});
    expect(revoked, isEmpty);
  });

  test('a wrong password or logging out is not an expired session', () async {
    await failWith('/auth/login', 401);
    await failWith('/auth/logout', 401);
    await failWith('/auth/login', 403, {
      'error_code': 'ACCOUNT_INACTIVE',
      'message': 'Your SUCard account is currently inactive.',
    });
    expect(revoked, isEmpty);
  });

  test('a late 401 of the previous student keeps the new session', () async {
    final storage = SessionStorage(await SharedPreferences.getInstance());
    server
      ..status = 401
      ..body = {'message': 'Unauthenticated.'};
    final request = client.get('/wallets');
    // The next student logs in before the answer arrives.
    server.onRequest = () => storage.saveToken('new-token');

    await expectLater(request, throwsA(isA<ApiException>()));
    expect(revoked, isEmpty);
  });

  test('post gives up after its time limit', () async {
    final storage = SessionStorage(await SharedPreferences.getInstance());
    final slow = ApiClient(
      storage,
      dio: Dio(BaseOptions(baseUrl: 'http://test/api/v1'))
        ..httpClientAdapter = _SilentServer(),
    );

    await expectLater(
      slow.post('/auth/logout', timeout: const Duration(milliseconds: 50)),
      throwsA(isA<ApiException>()
          .having((e) => e.isNetworkError, 'network error', isTrue)
          .having((e) => e.message, 'message', contains('too long'))),
    );
  });
}
