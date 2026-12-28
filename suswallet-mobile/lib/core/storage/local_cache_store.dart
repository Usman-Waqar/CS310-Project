import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/payment_card.dart';
import '../../models/transaction.dart';
import '../../models/wallet.dart';

/// Defaults to memory only. `main()` overrides it with the SQLite store.
final localCacheStoreProvider = Provider<LocalCacheStore>(
  (ref) => InMemoryCacheStore(),
);

/// Cached data together with the time the server sent it.
class CachedEntry<T> {
  const CachedEntry({required this.data, required this.savedAt});

  final T data;
  final DateTime savedAt;
}

/// Last successful API responses, kept separately for each student.
///
/// Every `read` returns `null` when nothing usable is saved. An empty list that
/// came from the server is a real entry, not `null`.
abstract interface class LocalCacheStore {
  Future<CachedEntry<WalletBundle>?> readWallets(String userId);
  Future<void> writeWallets(
    String userId,
    WalletBundle wallets,
    DateTime savedAt,
  );

  /// Latest transactions shown on Home.
  Future<CachedEntry<List<LedgerTransaction>>?> readRecentTransactions(
    String userId,
  );
  Future<void> writeRecentTransactions(
    String userId,
    List<LedgerTransaction> transactions,
    DateTime savedAt,
  );

  /// Full history (filter `ALL`) with the monthly summary.
  Future<CachedEntry<TransactionListData>?> readAllTransactions(String userId);
  Future<void> writeAllTransactions(
    String userId,
    TransactionListData data,
    DateTime savedAt,
  );

  Future<CachedEntry<List<PaymentCard>>?> readPaymentCards(String userId);
  Future<void> writePaymentCards(
    String userId,
    List<PaymentCard> cards,
    DateTime savedAt,
  );

  /// Newest save time across all of the student's cached data.
  Future<DateTime?> latestSavedAt(String userId);

  Future<void> clearUser(String userId);
  Future<void> clearAll();
  Future<void> close();
}

/// Keeps the cache in memory: used on the web, in widget tests, and when the
/// database can't be opened.
class InMemoryCacheStore implements LocalCacheStore {
  final _wallets = <String, CachedEntry<WalletBundle>>{};
  final _recent = <String, CachedEntry<List<LedgerTransaction>>>{};
  final _all = <String, CachedEntry<TransactionListData>>{};
  final _cards = <String, CachedEntry<List<PaymentCard>>>{};

  List<Map<String, CachedEntry<Object>>> get _tables =>
      [_wallets, _recent, _all, _cards];

  @override
  Future<CachedEntry<WalletBundle>?> readWallets(String userId) async =>
      _wallets[userId];

  @override
  Future<void> writeWallets(
    String userId,
    WalletBundle wallets,
    DateTime savedAt,
  ) async =>
      _wallets[userId] = CachedEntry(data: wallets, savedAt: savedAt);

  @override
  Future<CachedEntry<List<LedgerTransaction>>?> readRecentTransactions(
    String userId,
  ) async =>
      _recent[userId];

  @override
  Future<void> writeRecentTransactions(
    String userId,
    List<LedgerTransaction> transactions,
    DateTime savedAt,
  ) async =>
      _recent[userId] =
          CachedEntry(data: List.unmodifiable(transactions), savedAt: savedAt);

  @override
  Future<CachedEntry<TransactionListData>?> readAllTransactions(
    String userId,
  ) async =>
      _all[userId];

  @override
  Future<void> writeAllTransactions(
    String userId,
    TransactionListData data,
    DateTime savedAt,
  ) async =>
      _all[userId] = CachedEntry(data: data, savedAt: savedAt);

  @override
  Future<CachedEntry<List<PaymentCard>>?> readPaymentCards(
    String userId,
  ) async =>
      _cards[userId];

  @override
  Future<void> writePaymentCards(
    String userId,
    List<PaymentCard> cards,
    DateTime savedAt,
  ) async =>
      _cards[userId] =
          CachedEntry(data: List.unmodifiable(cards), savedAt: savedAt);

  @override
  Future<DateTime?> latestSavedAt(String userId) async {
    DateTime? latest;
    for (final table in _tables) {
      final savedAt = table[userId]?.savedAt;
      if (savedAt == null) continue;
      if (latest == null || savedAt.isAfter(latest)) latest = savedAt;
    }
    return latest;
  }

  @override
  Future<void> clearUser(String userId) async {
    for (final table in _tables) {
      table.remove(userId);
    }
  }

  @override
  Future<void> clearAll() async {
    for (final table in _tables) {
      table.clear();
    }
  }

  @override
  Future<void> close() async {}
}
