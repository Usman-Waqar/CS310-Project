import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suswallet_mobile/core/api/api_client.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/core/storage/session_storage.dart';
import 'package:suswallet_mobile/data/suswallet_repository.dart';

import 'test_fixtures.dart';

/// Answers every request with [body] and records what the app really sent.
class FakeServer implements HttpClientAdapter {
  int status = 200;
  Object? body = const <String, dynamic>{};

  late RequestOptions request;
  String sentText = '';

  Map<String, dynamic> get sentJson =>
      jsonDecode(sentText) as Map<String, dynamic>;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    final bytes = <int>[];
    if (requestStream != null) await requestStream.forEach(bytes.addAll);
    sentText = utf8.decode(bytes, allowMalformed: true);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late FakeServer server;
  late SusWalletRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'suswallet.auth_token': 'token'});
    final storage = SessionStorage(await SharedPreferences.getInstance());
    server = FakeServer();
    final dio = Dio(BaseOptions(baseUrl: 'http://test/api/v1'))
      ..httpClientAdapter = server;
    repository = SusWalletRepository(ApiClient(storage, dio: dio));
  });

  group('payment cards', () {
    test('list is read from GET /payment-cards', () async {
      server.body = {
        'data': [paymentCardJson(), null, 'bad'],
      };
      final cards = await repository.paymentCards();
      expect(server.request.method, 'GET');
      expect(server.request.path, '/payment-cards');
      expect(server.request.headers['Authorization'], 'Bearer token');
      expect(cards.single.displayLabel, 'Campus Debit •••• 4242');
    });

    test('create sends the last four digits as text', () async {
      server
        ..status = 201
        ..body = {'data': paymentCardJson(lastFour: '0424')};
      final card = await repository.createPaymentCard(
        nickname: ' Campus Debit ',
        brand: 'visa',
        lastFour: '0424',
        expiry: '08/28',
        isDefault: true,
      );
      expect(server.request.method, 'POST');
      expect(server.request.path, '/payment-cards');
      expect(server.sentJson, {
        'nickname': 'Campus Debit',
        'brand': 'VISA',
        'last_four': '0424',
        'expiry': '08/28',
        'is_default': true,
      });
      expect(card.lastFour, '0424');
    });

    test('update sends only the changed fields', () async {
      server.body = {'data': paymentCardJson(nickname: 'New name')};
      await repository.updatePaymentCard('card-1',
          nickname: 'New name', isDefault: false);
      expect(server.request.method, 'PATCH');
      expect(server.request.path, '/payment-cards/card-1');
      expect(server.sentJson, {'nickname': 'New name', 'is_default': false});
    });

    test('delete calls DELETE /payment-cards/{id}', () async {
      server.body = {'message': 'Funding card removed.'};
      await repository.deletePaymentCard('card-1');
      expect(server.request.method, 'DELETE');
      expect(server.request.path, '/payment-cards/card-1');
    });

    test('validation errors keep their field names', () async {
      server
        ..status = 422
        ..body = {
          'message': 'Expiry must be in MM/YY format (e.g. 08/28).',
          'errors': {
            'expiry': ['Expiry must be in MM/YY format (e.g. 08/28).'],
          },
        };
      await expectLater(
        repository.updatePaymentCard('card-1', expiry: '13/28'),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.fieldError('expiry'), 'expiry error',
                contains('MM/YY'))),
      );
    });
  });

  test('deposit includes the funding card only when one is chosen', () async {
    server.body = {
      'data': {'transaction': transactionJson(), 'wallets': walletsJson()},
    };
    await repository.deposit(
        amount: 25000, idempotencyKey: 'key', paymentCardId: 'card-1');
    expect(server.sentJson, {
      'amount': '250.00',
      'idempotency_key': 'key',
      'payment_card_id': 'card-1',
    });

    await repository.deposit(amount: 25000, idempotencyKey: 'key');
    expect(server.sentJson.containsKey('payment_card_id'), isFalse);
  });

  group('avatar', () {
    test('upload is a multipart POST with an avatar file', () async {
      server.body = {
        'data': {...userJson(), 'avatar_path': '/storage/avatars/me.jpg'},
      };
      final user = await repository.uploadAvatar(
        bytes: utf8.encode('image-bytes'),
        fileName: 'me.jpg',
      );
      expect(server.request.method, 'POST');
      expect(server.request.path, '/profile');
      expect(server.request.contentType,
          startsWith('multipart/form-data; boundary='));
      expect(server.sentText, contains('name="avatar"; filename="me.jpg"'));
      expect(server.sentText, contains('image-bytes'));
      expect(user.avatarPath, '/storage/avatars/me.jpg');
    });

    test('removal sends an explicit null', () async {
      server.body = {'data': userJson()};
      final user = await repository.removeAvatar();
      expect(server.request.method, 'PATCH');
      expect(server.sentJson, {'avatar_path': null});
      expect(user.avatarPath, isNull);
    });
  });
}
