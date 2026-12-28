import 'dart:io';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:suswallet_mobile/core/storage/local_cache_store.dart';
import 'package:suswallet_mobile/core/storage/session_storage.dart';
import 'package:suswallet_mobile/core/storage/sqflite_cache_store.dart';
import 'package:suswallet_mobile/core/storage/theme_storage.dart';
import 'package:suswallet_mobile/core/storage/ui_state_storage.dart';
import 'package:suswallet_mobile/models/payment_card.dart';
import 'package:suswallet_mobile/models/transaction.dart';
import 'package:suswallet_mobile/models/wallet.dart';
import 'package:suswallet_mobile/state/shell_tab.dart';
import 'package:suswallet_mobile/state/transactions_provider.dart';

import 'test_fixtures.dart';

final _savedAt = DateTime(2026, 12, 28, 14, 30);
final _wallets = WalletBundle.fromJson(walletsJson());

LedgerTransaction _tx(String id) => LedgerTransaction.fromJson(
      transactionJson(id: id, createdAt: '2026-12-28T10:00:00.000Z'),
    );

PaymentCard _card(String id, {String lastFour = '4242'}) =>
    PaymentCard.fromJson(paymentCardJson(id: id, lastFour: lastFour));

TransactionListData _history(List<LedgerTransaction> transactions) =>
    TransactionListData(
      filter: 'ALL',
      summary: MonthlySummary.fromJson(const {
        'deposited_this_month': '500.00',
        'spent_this_month': '125.50',
      }),
      transactions: transactions,
    );

Future<SharedPreferences> _prefs([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

void main() {
  sqfliteFfiInit();

  // The in-memory fallback has to behave exactly like the database.
  final stores = <String, Future<LocalCacheStore> Function()>{
    'SQLite': () => SqfliteCacheStore.open(
          factory: databaseFactoryFfi,
          dbPath: inMemoryDatabasePath,
        ),
    'In-memory': () async => InMemoryCacheStore(),
  };

  for (final MapEntry(key: name, value: open) in stores.entries) {
    group('$name cache', () {
      late LocalCacheStore store;

      setUp(() async => store = await open());
      tearDown(() => store.close());

      test('returns every list as it was saved, in the same order', () async {
        await store.writeWallets('a', _wallets, _savedAt);
        await store.writeRecentTransactions('a', [_tx('3'), _tx('2')], _savedAt);
        await store.writeAllTransactions(
          'a',
          _history([_tx('3'), _tx('2'), _tx('1')]),
          _savedAt,
        );
        await store.writePaymentCards(
          'a',
          [_card('z', lastFour: '0424'), _card('b')],
          _savedAt,
        );

        final wallets = await store.readWallets('a');
        expect(wallets!.data.toJson(), _wallets.toJson());
        expect(wallets.savedAt, _savedAt);

        final recent = await store.readRecentTransactions('a');
        expect(recent!.data.map((tx) => tx.id), ['3', '2']);

        final all = await store.readAllTransactions('a');
        expect(all!.data.transactions.map((tx) => tx.id), ['3', '2', '1']);
        expect(all.data.transactions.first.toJson(), _tx('3').toJson());
        expect(all.data.summary.depositedThisMonth, 50000);

        final cards = await store.readPaymentCards('a');
        expect(cards!.data.map((card) => card.id), ['z', 'b']);
        expect(cards.data.first.lastFour, '0424');
      });

      test('a new save replaces the old one', () async {
        await store.writePaymentCards('a', [_card('1'), _card('2')], _savedAt);
        final later = _savedAt.add(const Duration(hours: 1));
        await store.writePaymentCards('a', [_card('2')], later);

        final cards = await store.readPaymentCards('a');
        expect(cards!.data.map((card) => card.id), ['2']);
        expect(cards.savedAt, later);
      });

      test('an empty list is saved data, nothing saved is null', () async {
        expect(await store.readPaymentCards('a'), isNull);
        expect(await store.readWallets('a'), isNull);
        expect(await store.readAllTransactions('a'), isNull);

        await store.writePaymentCards('a', const [], _savedAt);
        await store.writeWallets('a', const WalletBundle.empty(), _savedAt);
        await store.writeAllTransactions('a', _history(const []), _savedAt);

        expect((await store.readPaymentCards('a'))!.data, isEmpty);
        expect((await store.readWallets('a'))!.data.isEmpty, isTrue);
        expect((await store.readAllTransactions('a'))!.data.transactions,
            isEmpty);
      });

      test('students never see or delete each other\'s data', () async {
        for (final user in ['a', 'b']) {
          await store.writeWallets(user, _wallets, _savedAt);
          await store.writePaymentCards(user, [_card('card-$user')], _savedAt);
          await store.writeAllTransactions(user, _history([_tx(user)]), _savedAt);
        }
        expect((await store.readPaymentCards('a'))!.data.single.id, 'card-a');

        await store.clearUser('a');
        expect(await store.readWallets('a'), isNull);
        expect(await store.readPaymentCards('a'), isNull);
        expect(await store.readAllTransactions('a'), isNull);
        expect((await store.readPaymentCards('b'))!.data.single.id, 'card-b');

        await store.clearAll();
        expect(await store.readWallets('b'), isNull);
        expect(await store.latestSavedAt('b'), isNull);
      });

      test('latestSavedAt is the newest save of that student', () async {
        final later = _savedAt.add(const Duration(minutes: 5));
        await store.writePaymentCards('a', const [], later);
        await store.writeWallets('a', _wallets, _savedAt);
        await store.writeWallets(
            'b', _wallets, later.add(const Duration(days: 1)));

        expect(await store.latestSavedAt('a'), later);
        expect(await store.latestSavedAt('nobody'), isNull);
      });
    });
  }

  group('SQLite cache file', () {
    late Directory dir;
    late String path;

    Future<SqfliteCacheStore> openStore() =>
        SqfliteCacheStore.open(factory: databaseFactoryFfi, dbPath: path);

    /// Changes the saved file directly, like damaged storage would.
    Future<void> damage(String sql) async {
      final db = await databaseFactoryFfi.openDatabase(path);
      await db.execute(sql);
      await db.close();
    }

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('suswallet_cache');
      path = p.join(dir.path, 'cache.db');
    });
    tearDown(() => dir.delete(recursive: true));

    test('keeps the data after the app is closed and reopened', () async {
      final first = await openStore();
      await first.writeWallets('a', _wallets, _savedAt);
      await first.close();

      final second = await openStore();
      addTearDown(second.close);
      expect((await second.readWallets('a'))!.data.mainBalance, 125000);
    });

    test('starts empty when the file is not a database', () async {
      await File(path).writeAsString('not a database ' * 500);

      final store = await openStore();
      addTearDown(store.close);
      expect(await store.readWallets('a'), isNull);
      await store.writeWallets('a', _wallets, _savedAt);
      expect(await store.readWallets('a'), isNotNull);
    });

    test('skips damaged rows and keeps the good ones', () async {
      final first = await openStore();
      await first.writePaymentCards(
          'a', [_card('1'), _card('2'), _card('3')], _savedAt);
      await first.writeAllTransactions('a', _history([_tx('1')]), _savedAt);
      await first.close();
      await damage("UPDATE cached_payment_cards SET payload_json = '{oops' "
          "WHERE card_id = '1'");
      await damage("UPDATE cached_payment_cards SET payload_json = '[1, 2]' "
          "WHERE card_id = '3'");
      await damage("UPDATE cached_monthly_summaries SET payload_json = ''");

      final second = await openStore();
      addTearDown(second.close);
      expect((await second.readPaymentCards('a'))!.data.single.id, '2');
      final history = (await second.readAllTransactions('a'))!.data;
      expect(history.transactions.single.id, '1');
      expect(history.summary.depositedThisMonth, 0);
    });

    test('unreadable data counts as missing, not as an empty account',
        () async {
      final first = await openStore();
      await first.writeWallets('a', _wallets, _savedAt);
      await first.writePaymentCards('a', [_card('1')], _savedAt);
      await first.close();
      await damage("UPDATE cached_wallets SET payload_json = 'null'");
      await damage("UPDATE cache_metadata SET updated_at = 'yesterday' "
          "WHERE resource_key = 'payment_cards'");

      final second = await openStore();
      addTearDown(second.close);
      expect(await second.readWallets('a'), isNull);
      expect(await second.readPaymentCards('a'), isNull);
    });

    test('a failing database never throws at the caller', () async {
      final store = await openStore();
      await store.close();

      await store.writeWallets('a', _wallets, _savedAt);
      expect(await store.readWallets('a'), isNull);
      expect(await store.latestSavedAt('a'), isNull);
    });
  });

  group('SharedPreferences', () {
    test('tab and filter are restored for the same student only', () async {
      final storage = UiStateStorage(await _prefs());
      await storage.saveTab('a', ShellTab.transactions);
      await storage.saveTransactionFilter('a', TransactionFilterOption.shuttle);

      expect(storage.readTab('a'), ShellTab.transactions);
      expect(
        storage.readTransactionFilter('a'),
        TransactionFilterOption.shuttle,
      );
      expect(storage.readTab('b'), ShellTab.home);
      expect(storage.readTransactionFilter('b'), TransactionFilterOption.all);

      // Saving only a tab for "b" must not hand over the filter of "a".
      await storage.saveTab('b', ShellTab.services);
      expect(storage.readTab('b'), ShellTab.services);
      expect(storage.readTransactionFilter('b'), TransactionFilterOption.all);

      await storage.clear();
      expect(storage.readTab('b'), ShellTab.home);
    });

    test('unknown or wrongly typed values fall back to defaults', () async {
      final prefs = await _prefs({
        UiStateStorage.ownerKey: 'a',
        UiStateStorage.tabKey: 'wallets',
        UiStateStorage.filterKey: 7,
        ThemeStorage.key: true,
        'suswallet.auth_token': 12,
        'suswallet.cached_user': ['x'],
      });

      final ui = UiStateStorage(prefs);
      expect(ui.readTab('a'), ShellTab.home);
      expect(ui.readTransactionFilter('a'), TransactionFilterOption.all);
      expect(ThemeStorage(prefs).themeMode, ThemeMode.light);
      expect(SessionStorage(prefs).token, isNull);
      expect(SessionStorage(prefs).cachedUser, isNull);
    });

    test('a damaged saved profile is ignored', () async {
      for (final raw in ['{broken', '[]', 'null', '{}']) {
        final prefs = await _prefs({'suswallet.cached_user': raw});
        expect(SessionStorage(prefs).cachedUser, isNull, reason: raw);
      }
    });
  });
}
