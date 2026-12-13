import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/core/api/api_client.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/features/auth/login_screen.dart';
import 'package:suswallet_mobile/features/settings/saved_cards_screen.dart';
import 'package:suswallet_mobile/state/shell_tab.dart';
import 'package:suswallet_mobile/state/transactions_provider.dart';

import 'fake_repository.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};
const _expiredMessage = 'Your session expired. Please log in again.';

/// Logout fails on the server because the token was already revoked.
class _RevokedTokenRepository extends FakeRepository {
  @override
  Future<void> logout() async =>
      throw const ApiException(message: 'Unauthenticated.', statusCode: 401);
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

/// Same as the API client seeing a 401 or 403 ACCOUNT_INACTIVE response
/// (that part is covered in api_client_test.dart).
Future<void> _serverEndsSession(
  WidgetTester tester,
  SessionEndReason reason,
) async {
  _container(tester).read(apiClientProvider).onSessionRevoked!(reason);
  await tester.pumpAndSettle();
}

/// Settings -> Saved Cards with the Add card form open on top.
Future<void> _openFormInSettings(WidgetTester tester) async {
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Saved Cards'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Add funding card'));
  await tester.pumpAndSettle();
}

Future<void> _logIn(WidgetTester tester) async {
  await tester.enterText(
    find.byType(TextFormField).first,
    'student@sabanciuniv.edu',
  );
  await tester.enterText(find.byType(TextFormField).last, 'password123');
  await tester.tap(find.text('Log In'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an expired session closes every page and returns to Login', (
    tester,
  ) async {
    await pumpApp(tester, prefs: _signedIn);
    _container(tester)
        .read(transactionFilterProvider.notifier)
        .select(TransactionFilterOption.shuttle);
    await _openFormInSettings(tester);

    await _serverEndsSession(tester, SessionEndReason.expired);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SavedCardsScreen), findsNothing);
    expect(find.text('Add funding card'), findsNothing);
    expect(find.text(_expiredMessage), findsOneWidget);
    // Nothing left to go back to.
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );

    // The next session starts clean, without the old message.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _logIn(tester);
    expect(find.text(_expiredMessage), findsNothing);
    expect(_container(tester).read(shellTabProvider), ShellTab.home);
    expect(
      _container(tester).read(transactionFilterProvider),
      TransactionFilterOption.all,
    );
  });

  testWidgets('an inactive account says so', (tester) async {
    await pumpApp(tester, prefs: _signedIn);
    await _openFormInSettings(tester);

    await _serverEndsSession(tester, SessionEndReason.inactive);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SavedCardsScreen), findsNothing);
    expect(
      find.text('Your SUCard account is currently inactive.'),
      findsOneWidget,
    );
  });

  testWidgets('Log Out confirms, even if the token was already revoked', (
    tester,
  ) async {
    await pumpApp(
      tester,
      prefs: _signedIn,
      repository: _RevokedTokenRepository(),
    );
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log Out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Log Out'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Logged out successfully.'), findsOneWidget);
    expect(find.text(_expiredMessage), findsNothing);

    await _logIn(tester);
    expect(_container(tester).read(shellTabProvider), ShellTab.home);
    expect(find.text('Simulation tools'), findsOneWidget);
  });
}
