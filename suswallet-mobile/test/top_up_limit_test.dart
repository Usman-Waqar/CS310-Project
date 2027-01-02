import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/core/utils/money.dart';
import 'package:suswallet_mobile/features/transfers/top_up_sheet.dart';

import 'fake_repository.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};

void main() {
  testWidgets('Max caps at ₺50.000 and larger amounts disable Top up', (
      tester,
      ) async {
    final repository = FakeRepository()..mainBalance = 6000000;

    await pumpApp(tester, prefs: _signedIn, repository: repository);

    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Top up').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Max'));
    await tester.pumpAndSettle();

    expect(find.text('50000,00'), findsOneWidget);
    final submitButton = find.widgetWithText(FilledButton, 'Top up Shuttle');
    expect(tester.widget<FilledButton>(submitButton).onPressed, isNotNull);

    await tester.enterText(find.byType(TextField), '50001');
    await tester.pumpAndSettle();

    expect(
      find.text(
        'You can top up at most '
            '${Money.formatWhole(TopUpSheet.maxAmount)} at a time.',
      ),
      findsOneWidget,
    );
    expect(tester.widget<FilledButton>(submitButton).onPressed, isNull);
  });

  testWidgets('Top up keeps its key after a network error, not after a 4xx', (
      tester,
      ) async {
    final repository = FakeRepository();

    await pumpApp(tester, prefs: _signedIn, repository: repository);

    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Top up').first);
    await tester.pumpAndSettle();

    final submitButton = find.widgetWithText(FilledButton, 'Top up Shuttle');

    // The server may have handled the request, so the retry keeps the key.
    repository.nextAllocationError =
        const ApiException(message: "Can't reach the server.");
    await tester.tap(submitButton);
    await tester.pumpAndSettle();
    expect(find.text("Can't reach the server."), findsOneWidget);

    // A rejected request is final, so the next try gets a new key.
    repository.nextAllocationError = const ApiException(
      message: 'Insufficient balance in Main Wallet.',
      statusCode: 422,
      errorCode: 'INSUFFICIENT_FUNDS',
    );
    await tester.tap(submitButton);
    await tester.pumpAndSettle();
    expect(find.text('Insufficient balance in Main Wallet.'), findsOneWidget);

    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(repository.allocationKeys, hasLength(3));
    expect(repository.allocationKeys[1], repository.allocationKeys[0]);
    expect(repository.allocationKeys[2], isNot(repository.allocationKeys[1]));
    expect(repository.allocations, [('SHUTTLE', 5000)]);
  });
}
