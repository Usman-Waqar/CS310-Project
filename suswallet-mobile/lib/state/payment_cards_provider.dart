import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/suswallet_repository.dart';
import '../models/payment_card.dart';
import 'session_controller.dart';

/// Saved funding cards of the signed-in student, default card first.
final paymentCardsProvider =
    AsyncNotifierProvider<PaymentCardsController, List<PaymentCard>>(
  PaymentCardsController.new,
);

class PaymentCardsController extends AsyncNotifier<List<PaymentCard>> {
  SusWalletRepository get _repository => ref.read(repositoryProvider);

  @override
  Future<List<PaymentCard>> build() async {
    final userId = ref.watch(sessionUserIdProvider);
    if (userId == null) return const [];
    return ref.read(repositoryProvider).paymentCards();
  }

  Future<PaymentCard> addCard({
    required String nickname,
    required String brand,
    required String lastFour,
    required String expiry,
    required bool isDefault,
  }) =>
      _mutate(
        () => _repository.createPaymentCard(
          nickname: nickname,
          brand: brand,
          lastFour: lastFour,
          expiry: expiry,
          isDefault: isDefault,
        ),
        offlineUpdate: (cards, saved) => [...cards, saved],
      );

  Future<PaymentCard> updateCard(
    String id, {
    required String nickname,
    required String brand,
    required String lastFour,
    required String expiry,
    required bool isDefault,
  }) =>
      _mutate(
        () => _repository.updatePaymentCard(
          id,
          nickname: nickname,
          brand: brand,
          lastFour: lastFour,
          expiry: expiry,
          isDefault: isDefault,
        ),
        offlineUpdate: (cards, saved) =>
            [for (final card in cards) card.id == id ? saved : card],
      );

  Future<void> deleteCard(String id) => _mutate(
        () => _repository.deletePaymentCard(id),
        offlineUpdate: (cards, _) =>
            cards.where((card) => card.id != id).toList(),
      );

  /// Runs [action], then reloads the list so the order and the default card
  /// match the server.
  ///
  /// Only a failing [action] throws. If just the reload fails, the change is
  /// already saved, so [offlineUpdate] is shown instead of an error. Otherwise
  /// the student would submit the form again and create a duplicate card.
  Future<T> _mutate<T>(
    Future<T> Function() action, {
    required List<PaymentCard> Function(List<PaymentCard> cards, T result)
        offlineUpdate,
  }) async {
    final userId = ref.read(sessionUserIdProvider);

    final T result;
    try {
      result = await action();
    } on ApiException catch (error) {
      // Already removed elsewhere: drop the stale card from the list.
      if (error.errorCode == 'PAYMENT_CARD_NOT_FOUND') ref.invalidateSelf();
      rethrow;
    }

    List<PaymentCard> cards;
    try {
      cards = await _repository.paymentCards();
    } catch (_) {
      cards = offlineUpdate(state.value ?? const [], result);
    }
    // Skip the update if the student logged out in the meantime.
    if (ref.read(sessionUserIdProvider) == userId) state = AsyncData(cards);
    return result;
  }
}
