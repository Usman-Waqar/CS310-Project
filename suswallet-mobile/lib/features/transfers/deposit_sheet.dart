import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/money.dart';
import '../../models/payment_card.dart';
import '../../state/payment_cards_provider.dart';
import '../../state/wallet_providers.dart';
import '../settings/saved_cards_screen.dart';
import 'amount_sheet_parts.dart';

/// How the Deposit pop-up was closed (`null` when it was just dismissed).
sealed class DepositSheetResult {
  const DepositSheetResult();
}

class DepositCompleted extends DepositSheetResult {
  const DepositCompleted(this.message);

  final String message;
}

class OpenSavedCards extends DepositSheetResult {
  const OpenSavedCards();
}

/// Opens the Deposit pop-up (simulated card top-up into the Main Wallet).
///
/// "Manage" and "Add card" close the pop-up first, and Saved Cards is then
/// opened from here, so a page is never stacked on top of an open sheet.
Future<void> showDepositSheet(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final result = await showAmountSheet<DepositSheetResult>(
    context,
        (_) => const DepositSheet(),
  );
  switch (result) {
    case DepositCompleted(:final message):
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    case OpenSavedCards():
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const SavedCardsScreen()),
      );
    case null:
      break;
  }
}

class DepositSheet extends ConsumerStatefulWidget {
  const DepositSheet({super.key});

  static const minAmount = 1000; // ₺10
  static const maxAmount = 500000; // ₺5.000
  static const quickAmounts = [5000, 10000, 25000, 50000];

  @override
  ConsumerState<DepositSheet> createState() => _DepositSheetState();
}

class _DepositSheetState extends ConsumerState<DepositSheet> {
  final _controller = TextEditingController(text: Money.toInput(25000));
  bool _submitting = false;
  String? _serverError;

  /// Card tapped by the student; until then the default card is used.
  String? _pickedCardId;

  // Reused when retrying the same amount and card, so a request that reached
  // the server before a network drop is replayed instead of charged twice.
  String? _idempotencyKey;
  (int amount, String? cardId)? _keyRequest;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _amount => Money.tryParseInput(_controller.text);

  String? get _validationMessage {
    final amount = _amount;
    if (amount == null || amount == 0) return null;
    if (amount < DepositSheet.minAmount) {
      return 'Minimum deposit is ${Money.formatWhole(DepositSheet.minAmount)}.';
    }
    if (amount > DepositSheet.maxAmount) {
      return 'Maximum deposit is ${Money.formatWhole(DepositSheet.maxAmount)}.';
    }
    return null;
  }

  bool get _isValid =>
      _amount != null && _amount! > 0 && _validationMessage == null;

  void _selectQuick(int amount) {
    setState(() {
      _controller.text = Money.toInput(amount);
      _serverError = null;
    });
  }

  PaymentCard? _selectedCard(List<PaymentCard> cards) {
    if (cards.isEmpty) return null;
    for (final card in cards) {
      if (card.id == _pickedCardId) return card;
    }
    return cards.firstWhere(
          (card) => card.isDefault,
      orElse: () => cards.first,
    );
  }

  void _pickCard(PaymentCard card) {
    setState(() {
      _pickedCardId = card.id;
      _serverError = null;
    });
  }

  void _reloadCards() => unawaited(
        ref.read(paymentCardsProvider.notifier).refresh().catchError((_) {}),
      );

  void _openSavedCards() => Navigator.of(context).pop(const OpenSavedCards());

  Future<void> _submit(String? cardId) async {
    final amount = _amount!;
    final request = (amount, cardId);
    if (_idempotencyKey == null || _keyRequest != request) {
      _idempotencyKey = LedgerActions.newIdempotencyKey();
      _keyRequest = request;
    }

    setState(() {
      _submitting = true;
      _serverError = null;
    });
    try {
      final result = await ref.read(ledgerActionsProvider).deposit(
        amount,
        idempotencyKey: _idempotencyKey!,
        paymentCardId: cardId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(DepositCompleted(
        'Deposited ${result.transaction.amountFormatted} to Main Wallet',
      ));
    } catch (error) {
      if (!mounted) return;
      if (error is ApiException) {
        // A rejected request (4xx) is final, so the next try gets a new key.
        final status = error.statusCode ?? 0;
        if (status >= 400 && status < 500) _idempotencyKey = null;
        // The card was removed elsewhere: reload the list without it.
        if (error.errorCode == 'INVALID_PAYMENT_CARD') {
          _pickedCardId = null;
          _reloadCards();
        }
      }
      setState(() {
        _submitting = false;
        _serverError = describeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final navyAccent = palette.isDark ? AppColors.primary : AppColors.navy;
    final balance = ref.watch(walletsProvider).value?.mainBalance ?? 0;
    final amount = _amount ?? 0;
    final cardsAsync = ref.watch(paymentCardsProvider);
    final cards = cardsAsync.value;
    final selectedCard = cards == null ? null : _selectedCard(cards);
    // Never deposit before knowing which card it should come from.
    final cardsReady = cards != null && !cardsAsync.isLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: 'Deposit',
          subtitle: 'to Main Wallet · Balance ${Money.format(balance)}',
        ),
        const SizedBox(height: 22),
        AmountInputField(
          controller: _controller,
          accent: AppColors.primary,
          onChanged: (_) => setState(() => _serverError = null),
        ),
        AmountError(_serverError ?? _validationMessage),
        const SizedBox(height: 14),
        Text(
          'Min ${Money.formatWhole(DepositSheet.minAmount)} · '
              'Max ${Money.formatWhole(DepositSheet.maxAmount)} · Simulated payment',
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.textMuted, fontSize: 13.5),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final (index, quick) in DepositSheet.quickAmounts.indexed) ...[
              if (index > 0) const SizedBox(width: 10),
              Expanded(
                child: QuickAmountChip(
                  label: Money.formatWhole(quick),
                  selected: amount == quick,
                  selectedColor: navyAccent,
                  onTap: _submitting ? null : () => _selectQuick(quick),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        _FundingCardSection(
          cardsAsync: cardsAsync,
          selected: selectedCard,
          onPick: _submitting ? null : _pickCard,
          onOpenSavedCards: _submitting ? null : _openSavedCards,
          onRetry: _reloadCards,
        ),
        const SizedBox(height: 6),
        SummaryLine(label: 'Deposit amount', value: Money.format(amount)),
        Divider(height: 1, color: palette.divider),
        SummaryLine(
          label: 'New Main Wallet balance',
          value: Money.format(balance + (_isValid ? amount : 0)),
          emphasized: true,
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _isValid && cardsReady && !_submitting
              ? () => _submit(selectedCard?.id)
              : null,
          style: FilledButton.styleFrom(backgroundColor: navyAccent),
          child: _submitting
              ? const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              color: Colors.white,
              strokeWidth: 2.5,
            ),
          )
              : Text('Deposit ${Money.format(amount)}'),
        ),
      ],
    );
  }
}

/// "Pay with" row: the saved cards to choose from, or the loading, error and
/// no-cards states.
class _FundingCardSection extends StatelessWidget {
  const _FundingCardSection({
    required this.cardsAsync,
    required this.selected,
    required this.onPick,
    required this.onOpenSavedCards,
    required this.onRetry,
  });

  final AsyncValue<List<PaymentCard>> cardsAsync;
  final PaymentCard? selected;
  final ValueChanged<PaymentCard>? onPick;
  final VoidCallback? onOpenSavedCards;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final cards = cardsAsync.value;

    final String status;
    final Widget action;
    if (cards != null) {
      status = cards.isEmpty ? 'Simulated bank card' : 'Pay with';
      action = TextButton(
        onPressed: onOpenSavedCards,
        child: Text(cards.isEmpty ? 'Add card' : 'Manage'),
      );
    } else if (cardsAsync.isLoading) {
      status = 'Loading saved cards…';
      action = const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2.2),
        ),
      );
    } else {
      status = describeError(cardsAsync.error!);
      action = TextButton(onPressed: onRetry, child: const Text('Retry'));
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
      decoration: BoxDecoration(
        color: palette.field,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.credit_card, color: AppColors.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  status,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              action,
            ],
          ),
          if (cards != null && cards.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  for (final card in cards)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(card.displayLabel),
                        selected: card.id == selected?.id,
                        onSelected:
                        onPick == null ? null : (_) => onPick!(card),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}