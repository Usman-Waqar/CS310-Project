import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suswallet_mobile/core/api/api_client.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/core/storage/session_storage.dart';

import 'fake_server.dart';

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
}
