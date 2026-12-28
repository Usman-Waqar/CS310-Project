import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/storage/local_cache_store.dart';
import '../data/suswallet_repository.dart';
import '../models/transaction.dart';
import '../models/wallet.dart';
import 'cached_controller.dart';
import 'payment_cards_provider.dart';
import 'session_controller.dart';
import 'sync_status_provider.dart';
import 'transactions_provider.dart';

/// Main Wallet + service wallets of the signed-in student.
final walletsProvider =
    AsyncNotifierProvider.autoDispose<WalletsController, WalletBundle>(
  WalletsController.new,
);

class WalletsController extends CachedController<WalletBundle> {
  @override
  String get resource => 'wallets';

  @override
  WalletBundle get signedOutValue => const WalletBundle.empty();

  @override
  Future<WalletBundle> fetch() => repository.wallets();

  @override
  Future<CachedEntry<WalletBundle>?> readCache(String userId) =>
      cache.readWallets(userId);

  @override
  Future<void> writeCache(
    String userId,
    WalletBundle data,
    DateTime loadedAt,
  ) =>
      cache.writeWallets(userId, data, loadedAt);

  /// Applies the fresh balances returned by a ledger mutation.
  void apply(WalletBundle wallets) {
    final userId = ref.read(sessionUserIdProvider);
    if (userId == null) return;
    beginChange();
    show(userId, wallets);
  }
}

/// Latest three transactions for the Home dashboard.
final recentTransactionsProvider = AsyncNotifierProvider.autoDispose<
    RecentTransactionsController, List<LedgerTransaction>>(
  RecentTransactionsController.new,
);

class RecentTransactionsController
    extends CachedController<List<LedgerTransaction>> {
  static const _limit = 3;

  @override
  String get resource => 'recent_transactions';

  @override
  List<LedgerTransaction> get signedOutValue => const [];

  @override
  Future<List<LedgerTransaction>> fetch() =>
      repository.recentTransactions(limit: _limit);

  @override
  Future<CachedEntry<List<LedgerTransaction>>?> readCache(String userId) =>
      cache.readRecentTransactions(userId);

  @override
  Future<void> writeCache(
    String userId,
    List<LedgerTransaction> data,
    DateTime loadedAt,
  ) =>
      cache.writeRecentTransactions(userId, data, loadedAt);

  /// Puts a transaction the server just made on top.
  void add(LedgerTransaction transaction) {
    final userId = ref.read(sessionUserIdProvider);
    final current = state.value;
    if (userId == null || current == null) return;
    beginChange();
    showLocalChange(
      userId,
      withTransaction(transaction, current).take(_limit).toList(),
    );
  }
}

final ledgerActionsProvider = Provider<LedgerActions>(LedgerActions.new);

/// Money-moving operations used by the Deposit and Top up pop-ups and the
/// Home simulation tools. Each one applies the balances from the response and
/// refreshes the transaction lists.
class LedgerActions {
  LedgerActions(this._ref);

  final Ref _ref;
  static const _uuid = Uuid();

  static String newIdempotencyKey() => _uuid.v4();

  SusWalletRepository get _repository => _ref.read(repositoryProvider);

  Future<LedgerResult> deposit(
    int amount, {
    required String idempotencyKey,
    String? paymentCardId,
  }) =>
      _run(() => _repository.deposit(
            amount: amount,
            idempotencyKey: idempotencyKey,
            paymentCardId: paymentCardId,
          ));

  Future<LedgerResult> allocate(
    String vendorCode,
    int amount, {
    required String idempotencyKey,
  }) =>
      _run(() => _repository.allocate(
            vendorCode: vendorCode,
            amount: amount,
            idempotencyKey: idempotencyKey,
          ));

  /// Simulation tools: a virtual SUCard tap at [vendorCode].
  Future<LedgerResult> tap(
    String vendorCode,
    int amount, {
    required String idempotencyKey,
  }) =>
      _run(() => _repository.simulateTap(
            vendorCode: vendorCode,
            amount: amount,
            idempotencyKey: idempotencyKey,
          ));

  /// Simulation tools: refunds the latest card tap.
  Future<LedgerResult> refundLastTap({required String idempotencyKey}) =>
      _run(() => _repository.refundLastTap(idempotencyKey: idempotencyKey));

  Future<LedgerResult> _run(Future<LedgerResult> Function() action) async {
    final userId = _ref.read(sessionUserIdProvider);
    final result = await action();
    // The student may have logged out while the request was running.
    if (_ref.read(sessionUserIdProvider) != userId) return result;

    // Shown and saved at once, so the change is still there if the connection
    // drops now. The refresh then brings the summary and refund marks.
    final recent = _ref.read(recentTransactionsProvider.notifier);
    final all = _ref.read(allTransactionsProvider.notifier);
    _ref.read(walletsProvider.notifier).apply(result.wallets);
    recent.add(result.transaction);
    all.add(result.transaction);
    unawaited(recent.refresh().catchError((_) {}));
    unawaited(all.refresh().catchError((_) {}));
    return result;
  }

  /// Pull-to-refresh for Home and Services. Throws the first error once every
  /// request has finished; the data loaded earlier stays on screen.
  Future<void> refreshAll() => Future.wait([
        _ref.read(walletsProvider.notifier).refresh(),
        _ref.read(recentTransactionsProvider.notifier).refresh(),
        _ref.read(allTransactionsProvider.notifier).refresh(),
        _ref.read(paymentCardsProvider.notifier).refresh(),
      ]);

  /// Refreshes everything without error messages: used when the connection
  /// changes, when the app is opened again and by the offline banner.
  Future<void> syncQuietly() async {
    if (_ref.read(sessionUserIdProvider) == null) return;
    if (_ref.read(syncStatusProvider).isSyncing) return;
    final status = _ref.read(syncStatusProvider.notifier)..setSyncing(true);
    try {
      await Future.wait([
        refreshAll(),
        _ref.read(sessionProvider.notifier).refreshProfile(),
      ]);
    } catch (_) {
      // The banner stays visible until a refresh succeeds.
    } finally {
      if (_ref.mounted) status.setSyncing(false);
    }
  }
}
