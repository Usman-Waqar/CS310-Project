import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../models/payment_card.dart';
import '../../state/payment_cards_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/offline_banner.dart';
import 'payment_card_form_sheet.dart';

/// Settings -> Saved Cards: add, edit and remove funding cards.
class SavedCardsScreen extends ConsumerStatefulWidget {
  const SavedCardsScreen({super.key});

  @override
  ConsumerState<SavedCardsScreen> createState() => _SavedCardsScreenState();
}

class _SavedCardsScreenState extends ConsumerState<SavedCardsScreen> {
  /// Card being removed; blocks further taps until the request finishes.
  String? _deletingId;

  Future<void> _refresh() async {
    try {
      await ref.read(paymentCardsProvider.notifier).refresh();
    } catch (error) {
      // The cards loaded earlier stay on screen.
      if (mounted) showAppSnack(context, describeError(error), error: true);
    }
  }

  Future<void> _openForm(int cardsCount, [PaymentCard? existing]) async {
    final saved = await showPaymentCardForm(
      context,
      existing: existing,
      existingCardsCount: cardsCount,
    );
    if (saved == null || !mounted) return;
    showAppSnack(
      context,
      existing == null ? 'Funding card added.' : 'Funding card updated.',
    );
  }

  Future<void> _delete(PaymentCard card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Remove this card?',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        content: Text(
          '${card.displayLabel} will no longer be available for deposits.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              minimumSize: const Size(96, 42),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _deletingId != null) return;

    setState(() => _deletingId = card.id);
    try {
      await ref.read(paymentCardsProvider.notifier).deleteCard(card.id);
      if (mounted) showAppSnack(context, 'Funding card removed.');
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(error), error: true);
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cardsAsync = ref.watch(paymentCardsProvider);

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: context.palette.headerBackground,
            child: const PageHeader(
              title: 'Saved Cards',
              subtitle: 'Cards you can deposit from',
              showBack: true,
            ),
          ),
          const OfflineBanner(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: _content(cardsAsync),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(AsyncValue<List<PaymentCard>> cardsAsync) {
    // Once cards are loaded they stay visible, even if a later refresh fails.
    final cards = cardsAsync.value;
    if (cards == null) {
      return [
        AppCard(
          child: cardsAsync.isLoading
              ? const AsyncSectionMessage(loading: true)
              : AsyncSectionMessage(
            message: describeError(cardsAsync.error!),
            onRetry: () => ref
                .read(paymentCardsProvider.notifier)
                .refresh()
                .catchError((_) {}),
          ),
        ),
      ];
    }

    return [
      if (cards.isEmpty)
        const AppCard(
          child: AsyncSectionMessage(
            message: 'No saved funding cards yet. '
                'Add a card below to use when depositing.',
          ),
        ),
      for (final card in cards)
        Padding(
          key: ValueKey(card.id),
          padding: const EdgeInsets.only(bottom: 12),
          child: _SavedCardTile(
            card: card,
            deleting: _deletingId == card.id,
            onEdit: _deletingId == null
                ? () => _openForm(cards.length, card)
                : null,
            onRemove: _deletingId == null ? () => _delete(card) : null,
          ),
        ),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: _deletingId == null ? () => _openForm(cards.length) : null,
        icon: const Icon(Icons.add),
        label: const Text('Add funding card'),
      ),
      const SizedBox(height: 16),
      const InfoNote(
        'Deposits are simulated. SUSWallet never asks for your full card '
            'number or CVV.',
      ),
    ];
  }
}

class _SavedCardTile extends StatelessWidget {
  const _SavedCardTile({
    required this.card,
    required this.deleting,
    required this.onEdit,
    required this.onRemove,
  });

  final PaymentCard card;
  final bool deleting;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: palette.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.credit_card,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        card.nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (card.isDefault) ...[
                      const SizedBox(width: 8),
                      const _DefaultBadge(),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                // Shrinks slightly on narrow phones instead of wrapping.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${card.brandLabel} •••• ${card.lastFour}'
                        ' · Exp ${card.expiry}',
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onEdit,
            tooltip: 'Edit ${card.nickname}',
            visualDensity: VisualDensity.compact,
            color: AppColors.primary,
            icon: const Icon(Icons.edit_outlined, size: 21),
          ),
          if (deleting)
            const Padding(
              padding: EdgeInsets.all(10),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            )
          else
            IconButton(
              onPressed: onRemove,
              tooltip: 'Remove ${card.nickname}',
              visualDensity: VisualDensity.compact,
              color: AppColors.danger,
              icon: const Icon(Icons.delete_outline_rounded, size: 22),
            ),
        ],
      ),
    );
  }
}

class _DefaultBadge extends StatelessWidget {
  const _DefaultBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: context.palette.successSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Text(
        'Default',
        style: TextStyle(
          color: AppColors.success,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}