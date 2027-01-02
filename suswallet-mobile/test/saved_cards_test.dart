import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/core/utils/card_expiry.dart';
import 'package:suswallet_mobile/data/suswallet_repository.dart';
import 'package:suswallet_mobile/features/settings/payment_card_form_sheet.dart';
import 'package:suswallet_mobile/features/settings/saved_cards_screen.dart';
import 'package:suswallet_mobile/features/transfers/deposit_sheet.dart';
import 'package:suswallet_mobile/models/payment_card.dart';
import 'package:suswallet_mobile/state/payment_cards_provider.dart';
import 'package:suswallet_mobile/state/session_controller.dart';

import 'fake_repository.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};
const _offline = ApiException(message: 'Server is offline.');

Future<void> _openSavedCards(WidgetTester tester) async {
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Saved Cards'));
  await tester.pumpAndSettle();
}

Future<void> _openDeposit(WidgetTester tester) async {
  await tester.tap(find.text('Deposit').first);
  await tester.pumpAndSettle();
}

Finder _formField(int index) => find
    .descendant(
      of: find.byType(PaymentCardFormSheet),
      matching: find.byType(TextFormField),
    )
    .at(index);

Future<void> _fillForm(
  WidgetTester tester, {
  required String nickname,
  required String lastFour,
  required String expiry,
}) async {
  await tester.enterText(_formField(0), nickname);
  await tester.enterText(_formField(1), lastFour);
  await tester.enterText(_formField(2), expiry);
}

SwitchListTile _defaultSwitch(WidgetTester tester) =>
    tester.widget<SwitchListTile>(find.byType(SwitchListTile));

FilledButton _depositButton(WidgetTester tester) => tester.widget<FilledButton>(
    find.widgetWithText(FilledButton, 'Deposit ₺250,00'));

void main() {
  group('Saved Cards screen', () {
    testWidgets('lists cards with the default first and a count in Settings',
        (tester) async {
      await pumpApp(tester, prefs: _signedIn);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);

      await tester.tap(find.text('Saved Cards'));
      await tester.pumpAndSettle();
      expect(find.text('Visa •••• 4242 · Exp 08/28'), findsOneWidget);
      expect(find.text('Mastercard •••• 8814 · Exp 11/27'), findsOneWidget);
      expect(find.text('Default'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Campus Debit')).dy,
        lessThan(tester.getTopLeft(find.text('Savings Card')).dy),
      );
    });

    testWidgets('validates and adds a card without changing the default',
        (tester) async {
      final repository = await pumpApp(tester, prefs: _signedIn);
      await _openSavedCards(tester);
      await tester.tap(find.text('Add funding card'));
      await tester.pumpAndSettle();

      expect(_defaultSwitch(tester).value, isFalse);
      expect(_defaultSwitch(tester).onChanged, isNotNull);

      await _fillForm(tester, nickname: ' a ', lastFour: '12', expiry: '1328');
      await tester.tap(find.text('Add card'));
      await tester.pumpAndSettle();
      expect(find.text('Use at least 2 characters.'), findsOneWidget);
      expect(find.text('Enter 4 digits.'), findsOneWidget);
      expect(find.text('Use MM/YY, e.g. 08/28.'), findsOneWidget);
      expect(repository.cards, hasLength(2));

      await _fillForm(
        tester,
        nickname: ' Garanti Debit ',
        lastFour: '0424',
        expiry: '0529',
      );
      await tester.tap(find.text('Troy'));
      await tester.pump();
      await tester.tap(find.text('Add card'));
      await tester.pumpAndSettle();

      expect(find.byType(PaymentCardFormSheet), findsNothing);
      expect(find.text('Funding card added.'), findsOneWidget);
      expect(find.text('Garanti Debit'), findsOneWidget);
      expect(find.text('Troy •••• 0424 · Exp 05/29'), findsOneWidget);
      expect(
        repository.cards.singleWhere((card) => card.isDefault).id,
        'card-campus',
      );
    });

    testWidgets('does not accept a card that has already expired',
        (tester) async {
      final repository = await pumpApp(tester, prefs: _signedIn);
      await _openSavedCards(tester);
      await tester.tap(find.text('Add funding card'));
      await tester.pumpAndSettle();

      await _fillForm(
        tester,
        nickname: 'Old Card',
        lastFour: '9911',
        expiry: '0120',
      );
      await tester.tap(find.text('Add card'));
      await tester.pumpAndSettle();

      expect(find.text('This card has expired.'), findsOneWidget);
      expect(find.byType(PaymentCardFormSheet), findsOneWidget);
      expect(repository.cards, hasLength(2));
    });

    testWidgets('edits a card and makes it the default', (tester) async {
      final repository = await pumpApp(tester, prefs: _signedIn);
      await _openSavedCards(tester);
      await tester.tap(find.byTooltip('Edit Savings Card'));
      await tester.pumpAndSettle();
      expect(find.text('11/27'), findsOneWidget);

      await tester.enterText(_formField(0), 'Main Savings');
      await tester.tap(find.byType(SwitchListTile));
      await tester.pump();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.text('Funding card updated.'), findsOneWidget);
      expect(find.text('Main Savings'), findsOneWidget);
      expect(find.text('Savings Card'), findsNothing);
      expect(
        repository.cards.singleWhere((card) => card.isDefault).id,
        'card-savings',
      );
    });

    testWidgets('asks before removing, and shows the empty state at the end',
        (tester) async {
      final repository = await pumpApp(tester, prefs: _signedIn);
      await _openSavedCards(tester);

      await tester.tap(find.byTooltip('Remove Campus Debit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repository.cards, hasLength(2));

      for (final name in ['Campus Debit', 'Savings Card']) {
        await tester.tap(find.byTooltip('Remove $name'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Remove'));
        await tester.pumpAndSettle();
        expect(find.text('Funding card removed.'), findsOneWidget);
        expect(find.text(name), findsNothing);
      }
      expect(repository.cards, isEmpty);
      expect(find.textContaining('No saved funding cards yet.'), findsOneWidget);

      // The first card has to be the default.
      await tester.tap(find.text('Add funding card'));
      await tester.pumpAndSettle();
      expect(_defaultSwitch(tester).value, isTrue);
      expect(_defaultSwitch(tester).onChanged, isNull);
      expect(
        find.text('Your first/only card is automatically set as default'),
        findsOneWidget,
      );
    });

    testWidgets('shows loading, then an error with Retry', (tester) async {
      final repository = FakeRepository()..paymentCardsGate = Completer<void>();
      await pumpApp(tester, prefs: _signedIn, repository: repository);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saved Cards'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.descendant(
          of: find.byType(SavedCardsScreen),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      repository.paymentCardsError = _offline;
      repository.paymentCardsGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Server is offline.'), findsOneWidget);

      repository.paymentCardsError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Campus Debit'), findsOneWidget);
    });

    testWidgets('a failed pull-to-refresh keeps the cards on screen',
        (tester) async {
      final repository = await pumpApp(tester, prefs: _signedIn);
      await _openSavedCards(tester);

      repository.paymentCardsError = _offline;
      await tester.fling(find.text('Campus Debit'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Server is offline.'), findsOneWidget);
      expect(find.text('Campus Debit'), findsOneWidget);
    });
  });

  group('Deposit pop-up', () {
    testWidgets('uses the default card, or the one that is picked',
        (tester) async {
      final repository = await pumpApp(tester, prefs: _signedIn);

      await _openDeposit(tester);
      await tester.tap(find.text('Deposit ₺250,00'));
      await tester.pumpAndSettle();

      await _openDeposit(tester);
      await tester.ensureVisible(find.text('Savings Card •••• 8814'));
      await tester.tap(find.text('Savings Card •••• 8814'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deposit ₺250,00'));
      await tester.pumpAndSettle();

      expect(repository.depositCardIds, ['card-campus', 'card-savings']);
    });

    testWidgets('Manage closes the pop-up first, and a new card shows up in it',
        (tester) async {
      await pumpApp(tester, prefs: _signedIn);
      await _openDeposit(tester);
      await tester.tap(find.text('Manage'));
      await tester.pumpAndSettle();
      expect(find.byType(DepositSheet), findsNothing);
      expect(find.byType(SavedCardsScreen), findsOneWidget);

      await tester.tap(find.text('Add funding card'));
      await tester.pumpAndSettle();
      await _fillForm(
        tester,
        nickname: 'Garanti',
        lastFour: '9012',
        expiry: '0529',
      );
      await tester.tap(find.text('Add card'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      await _openDeposit(tester);
      expect(find.text('Garanti •••• 9012'), findsOneWidget);
    });

    testWidgets('without cards it still deposits and offers Add card',
        (tester) async {
      final repository = FakeRepository()..cards.clear();
      await pumpApp(tester, prefs: _signedIn, repository: repository);

      await _openDeposit(tester);
      expect(find.text('Simulated bank card'), findsOneWidget);
      await tester.tap(find.text('Deposit ₺250,00'));
      await tester.pumpAndSettle();
      expect(repository.depositCardIds, [null]);

      await _openDeposit(tester);
      await tester.tap(find.text('Add card'));
      await tester.pumpAndSettle();
      expect(find.byType(DepositSheet), findsNothing);
      expect(find.byType(SavedCardsScreen), findsOneWidget);
    });

    testWidgets('Deposit stays disabled until the cards are loaded',
        (tester) async {
      final repository = FakeRepository()..paymentCardsGate = Completer<void>();
      await pumpApp(tester, prefs: _signedIn, repository: repository);

      await tester.tap(find.text('Deposit').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Loading saved cards…'), findsOneWidget);
      expect(_depositButton(tester).onPressed, isNull);

      repository.paymentCardsError = _offline;
      repository.paymentCardsGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Server is offline.'), findsOneWidget);
      expect(find.text('Simulated bank card'), findsNothing);
      expect(_depositButton(tester).onPressed, isNull);

      repository.paymentCardsError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Campus Debit •••• 4242'), findsOneWidget);
      expect(_depositButton(tester).onPressed, isNotNull);
    });

    testWidgets('keeps the key after a network drop, renews it after a 4xx',
        (tester) async {
      final repository = await pumpApp(tester, prefs: _signedIn);
      Future<void> deposit() async {
        await tester.tap(find.text('Deposit ₺250,00'));
        await tester.pumpAndSettle();
      }

      await _openDeposit(tester);
      repository.nextDepositError = _offline;
      await deposit();
      expect(find.text('Server is offline.'), findsOneWidget);

      // Same request again, rejected because the card is gone by now.
      repository.cards.removeWhere((card) => card.id == 'card-campus');
      repository.nextDepositError = const ApiException(
        message: 'The selected card is not available.',
        statusCode: 422,
        errorCode: 'INVALID_PAYMENT_CARD',
      );
      await deposit();
      expect(find.text('The selected card is not available.'), findsOneWidget);
      expect(find.text('Campus Debit •••• 4242'), findsNothing);

      await deposit();
      expect(repository.depositCardIds, ['card-savings']);
      final [first, second, third] = repository.depositKeys;
      expect(second, first);
      expect(third, isNot(first));
    });
  });

  group('PaymentCardsController', () {
    test('a saved change never fails because of the reload', () async {
      final repository = FakeRepository();
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          repositoryProvider.overrideWithValue(repository),
          sessionUserIdProvider.overrideWithValue('user-1'),
        ],
      );
      addTearDown(container.dispose);
      container.listen(paymentCardsProvider, (_, _) {});
      await container.read(paymentCardsProvider.future);
      final controller = container.read(paymentCardsProvider.notifier);
      List<String> names() => [
            for (final card in container.read(paymentCardsProvider).value!)
              card.nickname,
          ];

      repository.paymentCardsError = _offline;
      final added = await controller.addCard(
        nickname: 'Garanti',
        brand: PaymentCard.brandTroy,
        lastFour: '9012',
        expiry: '05/29',
        isDefault: false,
      );
      expect(names(), ['Campus Debit', 'Savings Card', 'Garanti']);

      await controller.updateCard(
        added.id,
        nickname: 'Garanti Debit',
        brand: added.brand,
        lastFour: added.lastFour,
        expiry: added.expiry,
        isDefault: false,
      );
      expect(names(), ['Campus Debit', 'Savings Card', 'Garanti Debit']);

      await controller.deleteCard('card-savings');
      expect(names(), ['Campus Debit', 'Garanti Debit']);
    });

    test('is empty when logged out', () async {
      final container = ProviderContainer(overrides: [
        repositoryProvider.overrideWithValue(FakeRepository()),
        sessionUserIdProvider.overrideWithValue(null),
      ]);
      addTearDown(container.dispose);
      expect(await container.read(paymentCardsProvider.future), isEmpty);
    });
  });

  test('a card is valid until the end of its expiry month', () {
    final january = DateTime(2027, 1, 31, 23, 59);
    expect(CardExpiry.isExpired('12/26', now: january), isTrue);
    expect(CardExpiry.isExpired('01/27', now: january), isFalse);
    expect(CardExpiry.isExpired('02/27', now: january), isFalse);
    expect(CardExpiry.isExpired('01/27', now: DateTime(2027, 2)), isTrue);
    expect(CardExpiry.isExpired('12/27', now: DateTime(2027, 12, 31)), isFalse);
    expect(CardExpiry.isExpired('12/27', now: DateTime(2028)), isTrue);
  });

  test('expiry is formatted as MM/YY while typing and deleting', () {
    final formatter = ExpiryInputFormatter();
    String format(String text) => formatter
        .formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          ),
        )
        .text;

    expect(format('0'), '0');
    expect(format('08'), '08');
    expect(format('082'), '08/2');
    expect(format('08/28'), '08/28');
    expect(format('08/281'), '08/28');
    expect(format('08/'), '08'); // Backspace over the last year digit.
    expect(format('a8/b2c9'), '82/9');
  });
}
