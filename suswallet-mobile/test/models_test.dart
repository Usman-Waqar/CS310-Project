import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/models/payment_card.dart';
import 'package:suswallet_mobile/models/transaction.dart';
import 'package:suswallet_mobile/models/user_profile.dart';
import 'package:suswallet_mobile/models/wallet.dart';

import 'test_fixtures.dart';

/// Sends [json] through a real encode/decode, like the API or storage would.
Map<String, dynamic> viaWire(Map<String, dynamic> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

void main() {
  test('UserProfile parses and round-trips the profile resource', () {
    final user = UserProfile.fromJson(userJson());
    expect(user.studentId, '00031234');
    expect(user.initials, 'SN');
    expect(user.maskedPhone, '+90 5** *** ** 12');
    expect(user.resolvedAvatarUrl, isNull);

    final copy = UserProfile.fromJson(user.toJson());
    expect(copy.email, user.email);
    expect(copy.fullName, user.fullName);
  });

  test('UserProfile resolves relative avatar paths against the API origin', () {
    final user = UserProfile.fromJson({
      ...userJson(),
      'avatar_path': '/storage/avatars/me.jpg',
      'avatar_url': 'http://localhost:8000/storage/avatars/me.jpg',
    });
    expect(user.resolvedAvatarUrl, endsWith(':8000/storage/avatars/me.jpg'));
  });

  test('WalletBundle parses main and service wallets', () {
    final bundle = WalletBundle.fromJson(walletsJson());
    expect(bundle.mainBalance, 125000);
    expect(bundle.services, hasLength(3));
    expect(bundle.serviceFor('SHUTTLE')?.balance, 8550);
    expect(bundle.serviceFor('PRINTING')?.vendor?.defaultTapPrice, 800);
    expect(bundle.serviceFor('UNKNOWN'), isNull);
  });

  test('LedgerTransaction parses the transaction resource', () {
    final tap = LedgerTransaction.fromJson(
      transactionJson(createdAt: '2026-11-14T16:15:00+03:00'),
    );
    expect(tap.isCardTap, isTrue);
    expect(tap.amount, 2150);
    expect(tap.amountFormatted, '-₺21,50');
    expect(tap.createdAt.toUtc(), DateTime.utc(2026, 11, 14, 13, 15));

    final allocation = LedgerTransaction.fromJson(transactionJson(
      type: 'ALLOCATION',
      amount: '50.00',
      sign: '',
      vendor: 'PRINTING',
      title: 'Allocated to Printing',
    ));
    expect(allocation.isAllocation, isTrue);
    expect(allocation.sign, isEmpty);
  });

  test('LedgerResult parses mutation responses', () {
    final result = LedgerResult.fromJson({
      'message': 'Deposit completed.',
      'idempotent_replay': false,
      'data': {
        'transaction': transactionJson(
          type: 'DEPOSIT',
          amount: '250.00',
          sign: '+',
          vendor: 'MAIN',
          title: 'Card deposit',
        ),
        'wallets': walletsJson(main: '1500.00'),
      },
    });

    expect(result.replayed, isFalse);
    expect(result.transaction.isDeposit, isTrue);
    expect(result.wallets.mainBalance, 150000);
  });

  group('PaymentCard', () {
    test('parses the payment card resource', () {
      final card = PaymentCard.fromJson(paymentCardJson(lastFour: '0424'));
      expect(card.lastFour, '0424');
      expect(card.brandLabel, 'Visa');
      expect(card.isDefault, isTrue);
      expect(card.displayLabel, 'Campus Debit •••• 0424');
      expect(card.createdAt?.toUtc(), DateTime.utc(2026, 12, 4, 9));
    });

    test('builds its own label when the server sends none', () {
      final card = PaymentCard.fromJson({
        ...paymentCardJson(nickname: 'Troy card', brand: 'troy'),
        'masked_label': null,
      });
      expect(card.brand, PaymentCard.brandTroy);
      expect(card.displayLabel, 'Troy card •••• 4242');
      expect(PaymentCard.fromJson(card.toJson()).displayLabel,
          card.displayLabel);
    });
  });

  group('toJson -> fromJson keeps every field', () {
    void expectRoundTrip(
      Map<String, dynamic> source,
      Map<String, dynamic> Function(Map<String, dynamic>) reparse,
    ) {
      final first = reparse(source);
      expect(first.keys, containsAll(source.keys));
      expect(reparse(viaWire(first)), first);
    }

    final ledgerJson = {
      'message': 'Deposit completed.',
      'idempotent_replay': true,
      'data': {'transaction': transactionJson(), 'wallets': walletsJson()},
    };
    final listJson = {
      'filter': 'SHUTTLE',
      'summary': <String, dynamic>{
        'deposited_this_month': '500.00',
        'spent_this_month': '21.5',
      },
      'transactions': [transactionJson(refunded: true)],
    };

    test('PaymentCard', () {
      final json = paymentCardJson(lastFour: '0424');
      expect(PaymentCard.fromJson(json).toJson()['last_four'], '0424');
      expectRoundTrip(json, (j) => PaymentCard.fromJson(j).toJson());
    });

    test('Vendor, Wallet and WalletBundle', () {
      final shuttle = WalletBundle.fromJson(walletsJson()).serviceFor('SHUTTLE')!;
      expect(shuttle.toJson()['balance'], '85.50');
      expect(shuttle.vendor!.toJson()['default_tap_price'], '21.50');

      expectRoundTrip(vendorJson('SHUTTLE', 'Shuttle', '21.50'),
          (j) => Vendor.fromJson(j).toJson());
      expectRoundTrip(walletsJson()['main_wallet'] as Map<String, dynamic>,
          (j) => Wallet.fromJson(j).toJson());
      expectRoundTrip(walletsJson(), (j) => WalletBundle.fromJson(j).toJson());
    });

    test('LedgerTransaction and LedgerResult', () {
      expectRoundTrip(
          transactionJson(), (j) => LedgerTransaction.fromJson(j).toJson());
      expectRoundTrip(ledgerJson, (j) => LedgerResult.fromJson(j).toJson());
    });

    test('MonthlySummary and TransactionListData', () {
      final summary = listJson['summary'] as Map<String, dynamic>;
      expect(MonthlySummary.fromJson(summary).toJson()['spent_this_month'],
          '21.50');
      expectRoundTrip(summary, (j) => MonthlySummary.fromJson(j).toJson());
      expectRoundTrip(
          listJson, (j) => TransactionListData.fromJson(j).toJson());
    });
  });

  group('missing or malformed fields never crash', () {
    test('every model accepts an empty object', () {
      expect(UserProfile.fromJson(const {}).id, '');
      expect(PaymentCard.fromJson(const {}).lastFour, '0000');
      expect(PaymentCard.fromJson(const {}).createdAt, isNull);
      expect(Vendor.fromJson(const {}).defaultTapPrice, 0);
      expect(Wallet.fromJson(const {}).balance, 0);
      expect(WalletBundle.fromJson(const {}).isEmpty, isTrue);
      expect(LedgerTransaction.fromJson(const {}).title, 'Transaction');
      expect(LedgerResult.fromJson(const {}).wallets.isEmpty, isTrue);
      expect(MonthlySummary.fromJson(const {}).spentThisMonth, 0);
      expect(TransactionListData.fromJson(const {}).transactions, isEmpty);
    });

    test('LedgerResult accepts null parts', () {
      expect(LedgerResult.fromJson(const {'data': null}).message, '');
      final result = LedgerResult.fromJson(
        const {'data': {'transaction': null, 'wallets': null}},
      );
      expect(result.transaction.id, '');
      expect(result.wallets.isEmpty, isTrue);
    });

    test('TransactionListData skips items that are not objects', () {
      final list = TransactionListData.fromJson({
        'summary': 'bad',
        'transactions': [null, 42, 'bad', <String, dynamic>{}],
      });
      expect(list.transactions, hasLength(1));
      expect(list.summary.depositedThisMonth, 0);
    });
  });
}
