import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/local_cache_store.dart';
import '../core/storage/ui_state_storage.dart';
import '../models/transaction.dart';
import 'cached_controller.dart';
import 'session_controller.dart';

/// Filter options matching backend `WalletFilter` enum and Step 2.1 wireframes.
enum TransactionFilterOption {
  all('ALL', 'All'),
  main('MAIN', 'Main'),
  shuttle('SHUTTLE', 'Shuttle'),
  cafeteria('CAFETERIA', 'Cafeteria'),
  printing('PRINTING', 'Printing');

  const TransactionFilterOption(this.code, this.label);

  final String code;
  final String label;
}

final transactionFilterProvider =
NotifierProvider<TransactionFilterController, TransactionFilterOption>(
  TransactionFilterController.new,
);

class TransactionFilterController extends Notifier<TransactionFilterOption> {
  /// Restores the student's last filter. Signing out deletes it, so the next
  /// sign-in starts on "All".
  @override
  TransactionFilterOption build() {
    final userId = ref.watch(sessionUserIdProvider);
    if (userId == null) return TransactionFilterOption.all;
    return ref.read(uiStateStorageProvider).readTransactionFilter(userId);
  }

  void select(TransactionFilterOption option) {
    state = option;
    final userId = ref.read(sessionUserIdProvider);
    if (userId == null) return;
    unawaited(
      ref.read(uiStateStorageProvider).saveTransactionFilter(userId, option),
    );
  }
}

/// Full transaction history and monthly summary, also saved for offline use.
final allTransactionsProvider = AsyncNotifierProvider.autoDispose<
    AllTransactionsController, TransactionListData>(
  AllTransactionsController.new,
);

class AllTransactionsController extends CachedController<TransactionListData> {
  @override
  String get resource => 'transactions_all';

  @override
  TransactionListData get signedOutValue => const TransactionListData.empty();

  @override
  Future<TransactionListData> fetch() => repository.transactions();

  @override
  Future<CachedEntry<TransactionListData>?> readCache(String userId) =>
      cache.readAllTransactions(userId);

  @override
  Future<void> writeCache(
    String userId,
    TransactionListData data,
    DateTime loadedAt,
  ) =>
      cache.writeAllTransactions(userId, data, loadedAt);

  /// Puts a transaction the server just made on top. The monthly summary stays
  /// as it was until the next refresh, because only the server calculates it.
  void add(LedgerTransaction transaction) {
    final userId = ref.read(sessionUserIdProvider);
    final current = state.value;
    if (userId == null || current == null) return;
    beginChange();
    showLocalChange(
      userId,
      TransactionListData(
        filter: current.filter,
        summary: current.summary,
        transactions: withTransaction(transaction, current.transactions),
      ),
    );
  }
}

/// [transaction] followed by [others], without listing it twice when the
/// server replayed an earlier request.
List<LedgerTransaction> withTransaction(
  LedgerTransaction transaction,
  List<LedgerTransaction> others,
) =>
    [transaction, ...others.where((other) => other.id != transaction.id)];

/// History for the selected filter. Filtering happens on the device, so the
/// filters also work offline and always show the same data.
final transactionsListProvider =
    Provider.autoDispose<AsyncValue<TransactionListData>>((ref) {
  final filter = ref.watch(transactionFilterProvider);
  return ref
      .watch(allTransactionsProvider)
      .whenData((data) => filterTransactions(data, filter));
});

/// Same result as `GET /transactions?wallet=…` on the backend: a transaction
/// belongs to every wallet it moved money in or out of.
TransactionListData filterTransactions(
  TransactionListData all,
  TransactionFilterOption filter,
) {
  if (filter == TransactionFilterOption.all) return all;
  final isMain = filter == TransactionFilterOption.main;
  return TransactionListData(
    filter: filter.code,
    summary: all.summary,
    transactions: [
      for (final tx in all.transactions)
        if (isMain
            ? tx.isDeposit || tx.isAllocation
            : !tx.isDeposit && tx.vendorCode == filter.code)
          tx.isAllocation ? tx.withSign(isMain ? '-' : '+') : tx,
    ],
  );
}
