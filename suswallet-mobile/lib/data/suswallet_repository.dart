import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/api/api_config.dart';
import '../core/utils/money.dart';
import '../models/payment_card.dart';
import '../models/transaction.dart';
import '../models/user_profile.dart';
import '../models/wallet.dart';

final repositoryProvider = Provider<SusWalletRepository>(
  (ref) => SusWalletRepository(ref.watch(apiClientProvider)),
);

class LoginResult {
  const LoginResult({required this.token, required this.user});

  final String token;
  final UserProfile user;
}

/// Typed access to the `/api/v1` endpoints used across the app.
class SusWalletRepository {
  SusWalletRepository(this._api);

  final ApiClient _api;

  // ---------------------------------------------------------------- Auth --

  Future<LoginResult> login({
    required String email,
    required String password,
    String deviceName = 'SUSWallet Mobile',
  }) async {
    final json = await _api.post('/auth/login', data: {
      'email': email,
      'password': password,
      'device_name': deviceName,
    });
    final data = _data(json);
    return LoginResult(
      token: data['token'].toString(),
      user: UserProfile.fromJson(_map(data['user'])),
    );
  }

  Future<UserProfile> me() async =>
      UserProfile.fromJson(_data(await _api.get('/auth/me')));

  Future<void> logout() async {
    await _api.post('/auth/logout', timeout: ApiConfig.logoutTimeout);
  }

  Future<String> resetPassword({
    required String email,
    required String studentId,
    required String newPassword,
  }) async {
    final json = await _api.post('/auth/forgot-password', data: {
      'email': email,
      'student_id': studentId,
      'password': newPassword,
      'password_confirmation': newPassword,
    });
    return (json['message'] ?? 'Password has been reset.').toString();
  }
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final json = await _api.put('/auth/password', data: {
      'current_password': currentPassword,
      'password': newPassword,
      'password_confirmation': newPassword,
    });
    return (json['message'] ?? 'Password changed successfully.').toString();
  }

  // ------------------------------------------------------------- Profile --

  Future<UserProfile> updateProfile({
    required String fullName,
    String? phone,
  }) async {
    final json = await _api.patch('/profile', data: {
      'full_name': fullName.trim(),
      'phone': (phone == null || phone.trim().isEmpty) ? null : phone.trim(),
    });
    return UserProfile.fromJson(_data(json));
  }

  Future<UserProfile> uploadAvatar({
    required List<int> bytes,
    required String fileName,
  }) async {
    final json = await _api.postMultipart(
      '/profile',
      FormData.fromMap({
        'avatar': MultipartFile.fromBytes(bytes, filename: fileName),
      }),
    );
    return UserProfile.fromJson(_data(json));
  }

  Future<UserProfile> removeAvatar() async => UserProfile.fromJson(
        _data(await _api.patch('/profile', data: {'avatar_path': null})),
      );

  // ------------------------------------------------------- Payment cards --

  /// Saved funding cards, default card first.
  Future<List<PaymentCard>> paymentCards() async {
    final items = (await _api.get('/payment-cards'))['data'];
    return items is List
        ? items
            .whereType<Map>()
            .map((item) => PaymentCard.fromJson(Map<String, dynamic>.from(item)))
            .toList()
        : const [];
  }

  Future<PaymentCard> createPaymentCard({
    required String nickname,
    required String brand,
    required String lastFour,
    required String expiry,
    bool isDefault = false,
  }) async {
    final json = await _api.post('/payment-cards', data: {
      'nickname': nickname.trim(),
      'brand': brand.toUpperCase(),
      'last_four': lastFour.trim(),
      'expiry': expiry.trim(),
      'is_default': isDefault,
    });
    return PaymentCard.fromJson(_data(json));
  }

  /// Sends only the fields that are given, so the rest stay unchanged.
  Future<PaymentCard> updatePaymentCard(
    String id, {
    String? nickname,
    String? brand,
    String? lastFour,
    String? expiry,
    bool? isDefault,
  }) async {
    final json = await _api.patch('/payment-cards/$id', data: {
      'nickname': ?nickname?.trim(),
      'brand': ?brand?.toUpperCase(),
      'last_four': ?lastFour?.trim(),
      'expiry': ?expiry?.trim(),
      'is_default': ?isDefault,
    });
    return PaymentCard.fromJson(_data(json));
  }

  Future<void> deletePaymentCard(String id) async {
    await _api.delete('/payment-cards/$id');
  }

  // ------------------------------------------------------------- Wallets --

  Future<WalletBundle> wallets() async =>
      WalletBundle.fromJson(_data(await _api.get('/wallets')));

  // -------------------------------------------------------- Transactions --

  /// Latest [limit] transactions across all wallets (Home recent list).
  Future<List<LedgerTransaction>> recentTransactions({int limit = 3}) async {
    final data = _data(await _api.get('/transactions', query: {
      'wallet': 'ALL',
      'limit': limit,
    }));
    final items = data['transactions'];
    return items is List
        ? items
            .whereType<Map>()
            .map((item) =>
                LedgerTransaction.fromJson(Map<String, dynamic>.from(item)))
            .toList()
        : const [];
  }

  /// Monthly summary + filtered transaction history (`ALL`, `MAIN`, `SHUTTLE`,
  /// `CAFETERIA`, `PRINTING`).
  Future<TransactionListData> transactions({String wallet = 'ALL'}) async {
    final data = _data(await _api.get('/transactions', query: {
      'wallet': wallet,
    }));
    return TransactionListData.fromJson(data);
  }

  /// Adds money to the Main Wallet, optionally from a saved funding card.
  Future<LedgerResult> deposit({
    required int amount,
    required String idempotencyKey,
    String? paymentCardId,
  }) async {
    final json = await _api.post('/transactions/deposit', data: {
      'amount': Money.toApi(amount),
      'idempotency_key': idempotencyKey,
      'payment_card_id': ?paymentCardId,
    });
    return LedgerResult.fromJson(json);
  }

  Future<LedgerResult> allocate({
    required String vendorCode,
    required int amount,
    required String idempotencyKey,
  }) async {
    final json = await _api.post('/transactions/allocate', data: {
      'vendor_code': vendorCode,
      'amount': Money.toApi(amount),
      'idempotency_key': idempotencyKey,
    });
    return LedgerResult.fromJson(json);
  }

  // ---------------------------------------------------------- Simulation --

  /// Simulated SUCard tap: charges [amount] from the vendor's service wallet.
  Future<LedgerResult> simulateTap({
    required String vendorCode,
    required int amount,
    required String idempotencyKey,
  }) async {
    final json = await _api.post('/transactions/tap', data: {
      'vendor_code': vendorCode,
      'amount': Money.toApi(amount),
      'idempotency_key': idempotencyKey,
    });
    return LedgerResult.fromJson(json);
  }

  /// Refunds the latest card tap (optionally limited to one vendor).
  Future<LedgerResult> refundLastTap({
    required String idempotencyKey,
    String? vendorCode,
  }) async {
    final json = await _api.post('/transactions/refund-last-tap', data: {
      'idempotency_key': idempotencyKey,
      'vendor_code': ?vendorCode,
    });
    return LedgerResult.fromJson(json);
  }

  // ------------------------------------------------------------- Helpers --

  static Map<String, dynamic> _data(Map<String, dynamic> json) =>
      _map(json['data']);

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
}
