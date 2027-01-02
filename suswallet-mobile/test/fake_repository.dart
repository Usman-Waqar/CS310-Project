import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suswallet_mobile/app.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/core/storage/session_storage.dart';
import 'package:suswallet_mobile/data/suswallet_repository.dart';
import 'package:suswallet_mobile/models/payment_card.dart';
import 'package:suswallet_mobile/models/transaction.dart';
import 'package:suswallet_mobile/models/user_profile.dart';
import 'package:suswallet_mobile/models/wallet.dart';

import 'test_fixtures.dart';

/// In-memory stand-in for the Laravel API.
class FakeRepository implements SusWalletRepository {
  int mainBalance = 125000;
  int shuttleBalance = 8550;
  String fullName = 'Student Name';
  String? phone = '+905321234512';
  final deposits = <int>[];
  final allocations = <(String, int)>[];
  final taps = <(String, int)>[];
  int refunds = 0;

  /// Card id sent with each deposit (`null` when no card was chosen).
  final depositCardIds = <String?>[];
  final depositKeys = <String>[];
  final allocationKeys = <String>[];

  /// Thrown by the next [deposit] only.
  ApiException? nextDepositError;

  /// Thrown by the next [allocate] only.
  ApiException? nextAllocationError;

  /// Thrown by [paymentCards] until it is set back to `null`.
  ApiException? paymentCardsError;

  /// Thrown by [transactions] until it is set back to `null`.
  ApiException? transactionsError;

  /// Keeps [paymentCards] loading until it completes.
  Completer<void>? paymentCardsGate;

  /// Saved cards in creation order; [paymentCards] sorts like the backend.
  final cards = <PaymentCard>[
    PaymentCard.fromJson(paymentCardJson(
      id: 'card-savings',
      nickname: 'Savings Card',
      brand: 'MASTERCARD',
      lastFour: '8814',
      expiry: '11/27',
      isDefault: false,
    )),
    PaymentCard.fromJson(paymentCardJson(id: 'card-campus')),
  ];
  int _nextCardNumber = 1;

  String? avatarPath;

  UserProfile get _user => UserProfile.fromJson({
    ...userJson(fullName: fullName),
    'phone': phone,
    'avatar_path': avatarPath,
  });

  WalletBundle get _wallets => WalletBundle.fromJson(walletsJson(
    main: _api(mainBalance),
    shuttle: _api(shuttleBalance),
  ));

  Map<String, dynamic> _walletsJson() =>
      walletsJson(main: _api(mainBalance), shuttle: _api(shuttleBalance));

  static String _api(int cents) =>
      '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';

  @override
  Future<LoginResult> login({
    required String email,
    required String password,
    String deviceName = '',
  }) async {
    if (password != 'password123') {
      throw const ApiException(
        message: 'Invalid university email or password.',
        statusCode: 401,
        errorCode: 'INVALID_CREDENTIALS',
      );
    }
    return LoginResult(
      token: 'test-token',
      user: _user,
    );
  }

  @override
  Future<UserProfile> me() async => _user;

  @override
  Future<void> logout() async {}

  @override
  Future<UserProfile> updateProfile({
    required String fullName,
    String? phone,
  }) async {
    this.fullName = fullName.trim();
    this.phone = phone;
    return _user;
  }

  @override
  Future<UserProfile> uploadAvatar({
    required List<int> bytes,
    required String fileName,
  }) async {
    avatarPath = '/storage/avatars/$fileName';
    return _user;
  }

  @override
  Future<UserProfile> removeAvatar() async {
    avatarPath = null;
    return _user;
  }

  // Payment cards follow the backend rules: the first card is always the
  // default, there is only ever one default, and when the default is demoted or
  // deleted the newest remaining card takes over.

  @override
  Future<List<PaymentCard>> paymentCards() async {
    await paymentCardsGate?.future;
    if (paymentCardsError case final error?) throw error;
    return [
      ...cards.where((card) => card.isDefault),
      ...cards.reversed.where((card) => !card.isDefault),
    ];
  }

  @override
  Future<PaymentCard> createPaymentCard({
    required String nickname,
    required String brand,
    required String lastFour,
    required String expiry,
    bool isDefault = false,
  }) async {
    final id = 'card-new-${_nextCardNumber++}';
    cards.add(PaymentCard.fromJson(paymentCardJson(
      id: id,
      nickname: nickname,
      brand: brand,
      lastFour: lastFour,
      expiry: expiry,
      isDefault: false,
    )));
    if (isDefault || cards.length == 1) _setDefault(id);
    return _cardById(id);
  }

  @override
  Future<PaymentCard> updatePaymentCard(
      String id, {
        String? nickname,
        String? brand,
        String? lastFour,
        String? expiry,
        bool? isDefault,
      }) async {
    final card = _cardById(id);
    cards[cards.indexOf(card)] = PaymentCard.fromJson(paymentCardJson(
      id: id,
      nickname: nickname ?? card.nickname,
      brand: brand ?? card.brand,
      lastFour: lastFour ?? card.lastFour,
      expiry: expiry ?? card.expiry,
      isDefault: card.isDefault,
    ));
    if (isDefault == true) {
      _setDefault(id);
    } else if (isDefault == false && card.isDefault && cards.length > 1) {
      _setDefault(cards.lastWhere((other) => other.id != id).id);
    }
    return _cardById(id);
  }

  @override
  Future<void> deletePaymentCard(String id) async {
    final card = _cardById(id);
    cards.remove(card);
    if (card.isDefault && cards.isNotEmpty) _setDefault(cards.last.id);
  }

  PaymentCard _cardById(String id) => cards.firstWhere(
        (card) => card.id == id,
    orElse: () => throw const ApiException(
      message: 'Saved payment card was not found.',
      statusCode: 404,
      errorCode: 'PAYMENT_CARD_NOT_FOUND',
    ),
  );

  void _setDefault(String id) {
    for (var i = 0; i < cards.length; i++) {
      cards[i] = PaymentCard.fromJson({
        ...cards[i].toJson(),
        'is_default': cards[i].id == id,
      });
    }
  }

  @override
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      'Password changed successfully.';

  @override
  Future<WalletBundle> wallets() async => _wallets;

  @override
  Future<List<LedgerTransaction>> recentTransactions({int limit = 3}) async =>
      [LedgerTransaction.fromJson(transactionJson())];

  @override
  Future<TransactionListData> transactions({String wallet = 'ALL'}) async {
    if (transactionsError case final error?) throw error;
    final allItems = [
      transactionJson(
        id: 'tx-shuttle',
        vendor: 'SHUTTLE',
        title: 'Shuttle fare',
        amount: '21.50',
        sign: '-',
      ),
      transactionJson(
        id: 'tx-deposit',
        type: 'DEPOSIT',
        vendor: 'MAIN',
        title: 'Card deposit',
        subtitle: 'Simulated top-up',
        amount: '500.00',
        sign: '+',
      ),
    ];
    final filtered = wallet == 'ALL'
        ? allItems
        : allItems.where((tx) => tx['vendor_code'] == wallet).toList();

    return TransactionListData.fromJson({
      'filter': wallet,
      'summary': {
        'deposited_this_month': '500.00',
        'deposited_this_month_formatted': '+₺500,00',
        'spent_this_month': '125.50',
        'spent_this_month_formatted': '-₺125,50',
      },
      'transactions': filtered,
    });
  }

  @override
  Future<LedgerResult> deposit({
    required int amount,
    required String idempotencyKey,
    String? paymentCardId,
  }) async {
    depositKeys.add(idempotencyKey);
    if (nextDepositError case final error?) {
      nextDepositError = null;
      throw error;
    }
    deposits.add(amount);
    depositCardIds.add(paymentCardId);
    mainBalance += amount;
    return LedgerResult.fromJson({
      'message': 'Deposit completed.',
      'idempotent_replay': false,
      'data': {
        'transaction': transactionJson(
          type: 'DEPOSIT',
          amount: _api(amount),
          sign: '+',
          vendor: 'MAIN',
          title: 'Card deposit',
        ),
        'wallets': _walletsJson(),
      },
    });
  }

  @override
  Future<LedgerResult> allocate({
    required String vendorCode,
    required int amount,
    required String idempotencyKey,
  }) async {
    allocationKeys.add(idempotencyKey);
    if (nextAllocationError case final error?) {
      nextAllocationError = null;
      throw error;
    }
    allocations.add((vendorCode, amount));
    mainBalance -= amount;
    return LedgerResult.fromJson({
      'message': 'Funds allocated to service wallet.',
      'idempotent_replay': false,
      'data': {
        'transaction': transactionJson(
          type: 'ALLOCATION',
          amount: _api(amount),
          sign: '',
          vendor: vendorCode,
          title: 'Allocated',
        ),
        'wallets': _walletsJson(),
      },
    });
  }

  @override
  Future<LedgerResult> simulateTap({
    required String vendorCode,
    required int amount,
    required String idempotencyKey,
  }) async {
    if (amount > shuttleBalance) {
      throw const ApiException(
        message: 'Insufficient balance in the Shuttle wallet.',
        statusCode: 422,
        errorCode: 'INSUFFICIENT_FUNDS',
      );
    }
    taps.add((vendorCode, amount));
    shuttleBalance -= amount;
    return LedgerResult.fromJson({
      'message': 'Card tap completed.',
      'idempotent_replay': false,
      'data': {
        'transaction': transactionJson(
          amount: _api(amount),
          vendor: vendorCode,
        ),
        'wallets': _walletsJson(),
      },
    });
  }

  @override
  Future<LedgerResult> refundLastTap({
    required String idempotencyKey,
    String? vendorCode,
  }) async {
    final (vendor, amount) = taps.removeLast();
    refunds++;
    shuttleBalance += amount;
    return LedgerResult.fromJson({
      'message': 'Refund completed.',
      'idempotent_replay': false,
      'data': {
        'transaction': transactionJson(
          type: 'REFUND',
          amount: _api(amount),
          sign: '+',
          vendor: vendor,
          title: 'Refund',
        ),
        'wallets': _walletsJson(),
      },
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Starts the whole app on a phone-sized screen with a [FakeRepository].
/// Pass `prefs: {'suswallet.auth_token': 'saved-token'}` to start signed in.
/// Use `settle: false` when something is meant to still be loading, and
/// [physicalSize] with [devicePixelRatio] for another screen size.
Future<FakeRepository> pumpApp(
    WidgetTester tester, {
      Map<String, Object> prefs = const {},
      FakeRepository? repository,
      List<Override> overrides = const [],
      bool settle = true,
      Size physicalSize = const Size(1170, 2532),
      double devicePixelRatio = 3,
    }) async {
  tester.view.physicalSize = physicalSize;
  tester.view.devicePixelRatio = devicePixelRatio;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(prefs);
  final sharedPrefs = await SharedPreferences.getInstance();
  repository ??= FakeRepository();

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPrefs),
        repositoryProvider.overrideWithValue(repository),
        ...overrides,
      ],
      child: const SusWalletApp(),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // Long enough for the saved session to load, while spinners keep going.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  return repository;
}
