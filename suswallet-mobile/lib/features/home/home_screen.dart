import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/service_style.dart';
import '../../core/utils/money.dart';
import '../../state/session_controller.dart';
import '../../state/shell_tab.dart';
import '../../state/wallet_providers.dart';
import '../../widgets/common.dart';
import '../transfers/deposit_sheet.dart';
import '../transfers/top_up_sheet.dart';
import 'recent_transaction_tile.dart';
import 'simulation_tools_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      await Future.wait([
        ref.read(ledgerActionsProvider).refreshAll(),
        // The cached profile stays if this fails; the balances report it.
        ref.read(sessionProvider.notifier).refreshProfile().catchError((_) {}),
      ]);
    } catch (error) {
      if (context.mounted) {
        showAppSnack(context, describeError(error), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Narrow screen or large text: the SUCard status moves under the name.
    final compact = MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(10) > 12;
    final user = ref.watch(sessionProvider).value;
    final statusPill = StatusPill(
      label: 'SUCard ${user?.sucardStatus ?? 'Active'}',
      active: user?.isActive ?? true,
    );
    final walletsAsync = ref.watch(walletsProvider);
    // Kept when a later refresh fails, so balances never disappear.
    final wallets = walletsAsync.value;
    final loading = wallets == null && walletsAsync.isLoading;
    final main = wallets?.main;
    final top = MediaQuery.paddingOf(context).top;

    return RefreshIndicator(
      onRefresh: () => _refresh(context, ref),
      edgeOffset: top,
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          OverlapHeader(
            overlap: 58,
            header: Padding(
              padding: EdgeInsets.fromLTRB(20, top + 20, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      UserAvatar(user: user, size: 54),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.fullName ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                height: 1.25,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              'Student ID ${user?.studentId ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 14,
                              ),
                            ),
                            if (compact) ...[
                              const SizedBox(height: 6),
                              statusPill,
                            ],
                          ],
                        ),
                      ),
                      if (!compact) ...[
                        const SizedBox(width: 8),
                        statusPill,
                      ],
                    ],
                  ),
                  const SizedBox(height: 26),
                  Text(
                    'Main Wallet · Unallocated',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: loading
                              ? const SizedBox(
                            height: 48,
                            width: 48,
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            ),
                          )
                              : Text(
                            // Never ₺0,00 when the balance is unknown.
                            main == null
                                ? '—'
                                : Money.format(main.balance),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 40,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _DepositPill(
                        onPressed: main == null
                            ? null
                            : () => showDepositSheet(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final (index, style)
                  in ServiceStyle.services.indexed) ...[
                    if (index > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _ServiceTile(
                        style: style,
                        balance: wallets?.serviceFor(style.code)?.balance,
                        loading: loading,
                        onTopUp: wallets?.serviceFor(style.code) == null
                            ? null
                            : () => showTopUpSheet(context, style.code),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (wallets == null && !loading)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: AppCard(
                child: AsyncSectionMessage(
                  message: describeError(walletsAsync.error!),
                  onRetry: () => _retryAll(ref),
                ),
              ),
            )
          else if (wallets != null && wallets.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: AppCard(
                child: AsyncSectionMessage(
                  message: 'No campus wallets found for your account.',
                ),
              ),
            ),
          // Stays usable without wallets: a tap then reports the API error.
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: SimulationToolsCard(),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: _RecentTransactionsCard(),
          ),
        ],
      ),
    );
  }
}

class _DepositPill extends StatelessWidget {
  const _DepositPill({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.add, size: 20),
      label: const Text('Deposit'),
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.navy,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.35),
        disabledForegroundColor: Colors.white.withValues(alpha: 0.8),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Coloured Shuttle / Cafeteria / Printing tile with a "+" top-up button.
class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.style,
    required this.balance,
    required this.loading,
    required this.onTopUp,
  });

  final ServiceStyle style;
  final int? balance;
  final bool loading;

  /// `null` while the wallet is not available; the "+" is hidden then.
  final VoidCallback? onTopUp;

  @override
  Widget build(BuildContext context) {
    final balanceLabel = balance != null
        ? Money.format(balance!)
        : (loading ? 'loading' : 'not available');
    return Semantics(
      button: true,
      enabled: onTopUp != null,
      label:
      '${style.label} wallet, $balanceLabel'
          '${onTopUp == null ? '' : '. Top up'}',
      excludeSemantics: true,
      child: Material(
        color: style.color,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTopUp,
          child: SizedBox(
            height: 120,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  child: Container(
                    width: 46,
                    height: 42,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.only(
                        bottomRight: Radius.circular(48),
                      ),
                    ),
                    padding: const EdgeInsets.only(left: 9, top: 7),
                    alignment: Alignment.topLeft,
                    child: Icon(style.icon, color: style.color, size: 22),
                  ),
                ),
                if (onTopUp != null)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.3),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.add,
                        color: Colors.white,
                        size: 17,
                      ),
                    ),
                  ),
                Positioned(
                  right: 12,
                  left: 8,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          style.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          balance == null ? '—' : Money.format(balance!),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentTransactionsCard extends ConsumerWidget {
  const _RecentTransactionsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentTransactionsProvider);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Recent Transactions',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => ref
                    .read(shellTabProvider.notifier)
                    .select(ShellTab.transactions),
                child: const Text(
                  'See all',
                  style: TextStyle(
                    color: AppColors.primary,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          recent.when(
            // A failed refresh keeps the list; the SnackBar reports it.
            skipError: true,
            loading: () => const AsyncSectionMessage(loading: true),
            error: (error, _) => AsyncSectionMessage(
              message: describeError(error),
              onRetry: () => ref
                  .read(recentTransactionsProvider.notifier)
                  .refresh()
                  .catchError((_) {}),
            ),
            data: (transactions) => transactions.isEmpty
                ? const AsyncSectionMessage(
              message: 'No transactions yet. Deposit to get started.',
            )
                : Column(
              children: [
                for (final tx in transactions)
                  RecentTransactionTile(transaction: tx),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Retry after a failed first load: reloads everything pull-to-refresh does.
/// A new failure shows up again in the error message, so it is not rethrown.
void _retryAll(WidgetRef ref) {
  ref.read(ledgerActionsProvider).refreshAll().catchError((_) {});
}