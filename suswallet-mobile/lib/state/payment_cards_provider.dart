import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../core/storage/local_cache_store.dart';
import '../models/payment_card.dart';
import 'cached_controller.dart';
import 'session_controller.dart';

/// Saved funding cards of the signed-in student, default card first.
final paymentCardsProvider = AsyncNotifierProvider.autoDispose<
    PaymentCardsController, List<PaymentCard>>(
  PaymentCardsController.new,
);

class PaymentCardsController extends CachedController<List<PaymentCard>> {
  @override
  String get resource => 'payment_cards';

  @override
  List<PaymentCard> get signedOutValue => const [];

  @override
  Future<List<PaymentCard>> fetch() => repository.paymentCards();

  @override
  Future<CachedEntry<List<PaymentCard>>?> readCache(String userId) =>
      cache.readPaymentCards(userId);

  @override
  Future<void> writeCache(
    String userId,
    List<PaymentCard> data,
    DateTime loadedAt,
  ) =>
      cache.writePaymentCards(userId, data, loadedAt);

  Future<PaymentCard> addCard({
    required String nickname,
    required String brand,
    required String lastFour,
    required String expiry,
    required bool isDefault,
  }) =>
      _mutate(
        () => repository.createPaymentCard(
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
        () => repository.updatePaymentCard(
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
        () => repository.deletePaymentCard(id),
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
      if (error.errorCode == 'PAYMENT_CARD_NOT_FOUND' && ref.mounted) {
        unawaited(refresh().catchError((_) {}));
      }
      rethrow;
    }
    // The student may have logged out while the request was running.
    if (userId == null ||
        !ref.mounted ||
        ref.read(sessionUserIdProvider) != userId) {
      return result;
    }

    final version = beginChange();
    try {
      final cards = await fetch();
      if (isCurrent(userId, version)) show(userId, cards);
    } catch (error) {
      if (!isCurrent(userId, version)) return result;
      showLocalChange(userId, offlineUpdate(state.value ?? const [], result));
      markStale(error);
    }
    return result;
  }
}
