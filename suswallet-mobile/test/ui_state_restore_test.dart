import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suswallet_mobile/core/api/api_client.dart';
import 'package:suswallet_mobile/core/storage/ui_state_storage.dart';
import 'package:suswallet_mobile/features/auth/login_screen.dart';
import 'package:suswallet_mobile/state/shell_tab.dart';
import 'package:suswallet_mobile/state/transactions_provider.dart';

import 'fake_repository.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

Future<void> _openShuttleTransactions(WidgetTester tester) async {
  await tester.tap(find.text('Transactions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Shuttle').last);
  await tester.pumpAndSettle();
}

/// Closes the app and starts it again with whatever it saved on the device.
Future<void> _restartApp(WidgetTester tester) async {
  final prefs = await SharedPreferences.getInstance();
  final saved = {for (final key in prefs.getKeys()) key: prefs.get(key)!};
  await tester.pumpWidget(const SizedBox());
  await pumpApp(tester, prefs: saved);
}

void _expectStartState(WidgetTester tester) {
  final container = _container(tester);
  expect(container.read(shellTabProvider), ShellTab.home);
  expect(
    container.read(transactionFilterProvider),
    TransactionFilterOption.all,
  );
}

void main() {
  testWidgets('reopens on the last tab and Transactions filter',
      (tester) async {
    await pumpApp(tester, prefs: _signedIn);
    _expectStartState(tester);
    await _openShuttleTransactions(tester);

    await _restartApp(tester);

    expect(find.text('Deposited this month').hitTestable(), findsOneWidget);
    expect(find.text('Shuttle fare').hitTestable(), findsOneWidget);
    expect(find.text('Card deposit').hitTestable(), findsNothing);
    expect(
      _container(tester).read(transactionFilterProvider),
      TransactionFilterOption.shuttle,
    );
  });

  testWidgets('an expired session forgets the tab and filter',
      (tester) async {
    await pumpApp(tester, prefs: _signedIn);
    await _openShuttleTransactions(tester);

    _container(tester).read(apiClientProvider).onSessionRevoked!(
        SessionEndReason.expired);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get(UiStateStorage.tabKey), isNull);
    expect(prefs.get(UiStateStorage.filterKey), isNull);

    await tester.enterText(
        find.byType(TextFormField).first, 'student@sabanciuniv.edu');
    await tester.enterText(find.byType(TextFormField).last, 'password123');
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    _expectStartState(tester);
  });
}
