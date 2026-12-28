import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/ui_state_storage.dart';
import '../data/suswallet_repository.dart';
import '../models/transaction.dart';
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

/// Fetches the monthly summary and filtered transactions for the active tab.
final transactionsListProvider =
FutureProvider<TransactionListData>((ref) async {
  final userId = ref.watch(sessionUserIdProvider);
  if (userId == null) return const TransactionListData.empty();
  final filter = ref.watch(transactionFilterProvider);
  return ref.read(repositoryProvider).transactions(wallet: filter.code);
});