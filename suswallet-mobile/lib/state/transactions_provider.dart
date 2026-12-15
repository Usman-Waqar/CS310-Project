import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  /// Back to "All" whenever a student signs in or out.
  @override
  TransactionFilterOption build() {
    ref.watch(sessionUserIdProvider);
    return TransactionFilterOption.all;
  }

  void select(TransactionFilterOption option) => state = option;
}

/// Fetches the monthly summary and filtered transactions for the active tab.
final transactionsListProvider =
FutureProvider<TransactionListData>((ref) async {
  final userId = ref.watch(sessionUserIdProvider);
  if (userId == null) return const TransactionListData.empty();
  final filter = ref.watch(transactionFilterProvider);
  return ref.read(repositoryProvider).transactions(wallet: filter.code);
});