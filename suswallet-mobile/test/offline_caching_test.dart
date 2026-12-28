import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/core/storage/local_cache_store.dart';
import 'package:suswallet_mobile/core/sync/connection_changes.dart';
import 'package:suswallet_mobile/data/suswallet_repository.dart';
import 'package:suswallet_mobile/features/auth/login_screen.dart';
import 'package:suswallet_mobile/models/payment_card.dart';
import 'package:suswallet_mobile/models/transaction.dart';
import 'package:suswallet_mobile/models/user_profile.dart';
import 'package:suswallet_mobile/models/wallet.dart';
import 'package:suswallet_mobile/state/session_controller.dart';
import 'package:suswallet_mobile/state/transactions_provider.dart';
import 'package:suswallet_mobile/state/wallet_providers.dart';

import 'fake_repository.dart';
import 'test_fixtures.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};
const _offline = ApiException(message: 'Can\'t reach the server.');
final _userId = UserProfile.fromJson(userJson()).id;

/// [FakeRepository] with a connection that can drop, fail or be slow.
class _Server extends FakeRepository {
  /// Thrown by every request while it is set.
  ApiException? error;

  /// Thrown by requests that only load data.
  ApiException? loadError;

  /// Keeps loading the wallets until it completes.
  Completer<void>? walletsGate;
  Completer<void>? logoutGate;
  int logouts = 0;

  /// Student returned by the next login.
  String loginId = _userId;

  void _check() {
    if (error case final error?) throw error;
  }

  void _checkLoad() {
    _check();
    if (loadError case final error?) throw error;
  }

  @override
  Future<LoginResult> login({
    required String email,
    required String password,
    String deviceName = '',
  }) async =>
      LoginResult(
        token: 'token-$loginId',
        user: UserProfile.fromJson({...userJson(), 'id': loginId}),
      );

  @override
  Future<UserProfile> me() async {
    _checkLoad();
    return super.me();
  }

  @override
  Future<void> logout() async {
    logouts++;
    await logoutGate?.future;
  }

  @override
  Future<WalletBundle> wallets() async {
    final answer = await super.wallets();
    await walletsGate?.future;
    _checkLoad();
    return answer;
  }

  @override
  Future<List<LedgerTransaction>> recentTransactions({int limit = 3}) async {
    _checkLoad();
    return super.recentTransactions(limit: limit);
  }

  @override
  Future<TransactionListData> transactions({String wallet = 'ALL'}) async {
    _checkLoad();
    return super.transactions(wallet: wallet);
  }

  @override
  Future<List<PaymentCard>> paymentCards() async {
    _checkLoad();
    return super.paymentCards();
  }

  @override
  Future<LedgerResult> deposit({
    required int amount,
    required String idempotencyKey,
    String? paymentCardId,
  }) async {
    _check();
    return super.deposit(
      amount: amount,
      idempotencyKey: idempotencyKey,
      paymentCardId: paymentCardId,
    );
  }
}

/// One phone: its saved data survives restarting the app.
class _Phone {
  final server = _Server();
  final cache = InMemoryCacheStore();
  final connection = StreamController<bool>.broadcast();

  Future<void> start(
    WidgetTester tester, {
    Map<String, Object> prefs = _signedIn,
    bool settle = true,
  }) =>
      pumpApp(
        tester,
        prefs: prefs,
        repository: server,
        settle: settle,
        overrides: [
          localCacheStoreProvider.overrideWithValue(cache),
          connectionChangesProvider.overrideWithValue(connection.stream),
        ],
      );

  Future<void> restart(WidgetTester tester, {bool settle = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = {for (final key in prefs.getKeys()) key: prefs.get(key)!};
    await tester.pumpWidget(const SizedBox());
    await start(tester, prefs: saved, settle: settle);
  }
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

Finder _onScreen(String text) => find.text(text).hitTestable();
final _banner = find.textContaining('Last updated');

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).hitTestable().last);
  await tester.pumpAndSettle();
}

void main() {
  group('Offline', () {
    testWidgets('reopening the app shows every saved list and when it was saved',
        (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      expect(_banner, findsNothing);

      phone.server.error = _offline;
      await phone.restart(tester);

      expect(find.byType(LoginScreen), findsNothing);
      expect(_onScreen('₺1.250,00'), findsOneWidget);
      expect(_onScreen('₺85,50'), findsOneWidget);
      expect(_onScreen('Shuttle fare'), findsOneWidget);
      expect(find.textContaining('Offline · Last updated Today'),
          findsOneWidget);
      expect(find.text('Retry'), findsNothing);

      await _tap(tester, 'Services');
      expect(_onScreen('₺240,00'), findsOneWidget);

      await _tap(tester, 'Transactions');
      expect(_onScreen('Card deposit'), findsOneWidget);
      expect(_onScreen('+₺500,00'), findsWidgets);
      await _tap(tester, 'Shuttle');
      expect(_onScreen('Card deposit'), findsNothing);
      expect(_onScreen('Shuttle fare'), findsOneWidget);

      await _tap(tester, 'Settings');
      await _tap(tester, 'Saved Cards');
      expect(_onScreen('Campus Debit'), findsOneWidget);
      expect(_banner.hitTestable(), findsOneWidget);
    });

    testWidgets('without saved data there is an error, not a banner',
        (tester) async {
      final phone = _Phone()..server.loadError = _offline;
      await phone.start(tester, prefs: {
        ..._signedIn,
        'suswallet.cached_user': '{"id": "$_userId", "full_name": "Student"}',
      });

      expect(find.text('Retry'), findsWidgets);
      expect(_banner, findsNothing);
    });

    testWidgets('Refresh keeps the banner until everything is up to date',
        (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      phone.server.error = _offline;
      await phone.restart(tester);

      await _tap(tester, 'Refresh');
      expect(_banner, findsOneWidget);

      // The server is back, but the cards still fail.
      phone.server
        ..error = null
        ..paymentCardsError = const ApiException(
          message: 'Server error.',
          statusCode: 500,
        );
      await _tap(tester, 'Refresh');
      expect(find.textContaining('Could not refresh · Last updated'),
          findsOneWidget);

      phone.server.paymentCardsError = null;
      await _tap(tester, 'Refresh');
      expect(_banner, findsNothing);
    });

    testWidgets('a deposit fails with a message and can be tried again',
        (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      phone.server.error = _offline;

      await tester.tap(find.text('Deposit').first);
      await tester.pumpAndSettle();
      await _tap(tester, 'Deposit ₺250,00');

      expect(find.text('Can\'t reach the server.'), findsOneWidget);
      phone.server.error = null;
      await _tap(tester, 'Deposit ₺250,00');
      expect(phone.server.deposits, [25000]);
    });
  });

  group('Changes update the saved data', () {
    testWidgets('a deposit survives losing the connection and restarting',
        (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      // The deposit still arrives, but nothing can be loaded afterwards.
      phone.server.loadError = _offline;

      await tester.tap(find.text('Deposit').first);
      await tester.pumpAndSettle();
      await _tap(tester, 'Deposit ₺250,00');
      expect(_onScreen('₺1.500,00'), findsOneWidget);
      // On screen, but still behind the "Deposited" message.
      expect(find.text('+₺250,00'), findsOneWidget);

      await phone.restart(tester);
      expect(_onScreen('₺1.500,00'), findsOneWidget);
      expect(_onScreen('+₺250,00'), findsOneWidget);
      await _tap(tester, 'Transactions');
      expect(_onScreen('+₺250,00'), findsOneWidget);
    });

    testWidgets('a removed card stays removed offline', (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      await _tap(tester, 'Settings');
      await _tap(tester, 'Saved Cards');
      phone.server.loadError = _offline;
      await tester.tap(find.byTooltip('Remove Savings Card'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Remove');
      expect(find.text('Savings Card'), findsNothing);

      final saved = await phone.cache.readPaymentCards(_userId);
      expect(saved!.data.map((card) => card.nickname), ['Campus Debit']);
    });

    testWidgets('a slow older answer never replaces a newer balance',
        (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      final gate = phone.server.walletsGate = Completer<void>();
      await phone.restart(tester);
      phone.server.walletsGate = null;

      // The old balance is still on its way when the deposit completes.
      await _container(tester)
          .read(ledgerActionsProvider)
          .deposit(25000, idempotencyKey: 'key');
      gate.complete();
      await tester.pumpAndSettle();

      expect(_onScreen('₺1.500,00'), findsOneWidget);
      final saved = await phone.cache.readWallets(_userId);
      expect(saved!.data.mainBalance, 150000);
    });
  });

  group('Connection', () {
    testWidgets('refreshes by itself when the connection is back',
        (tester) async {
      final phone = _Phone();
      await phone.start(tester);

      phone.server.error = _offline;
      phone.connection.add(false);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.textContaining('Offline · Last updated'), findsOneWidget);

      phone.server
        ..error = null
        ..mainBalance = 99900;
      phone.connection.add(true);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(_banner, findsNothing);
      expect(_onScreen('₺999,00'), findsOneWidget);
    });

    testWidgets('refreshes when the app is opened again', (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      phone.server.error = _offline;
      await phone.restart(tester);
      expect(_banner, findsOneWidget);

      phone.server.error = null;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(_banner, findsNothing);
    });
  });

  group('Signing out', () {
    testWidgets('deletes saved data, and late answers can\'t bring it back',
        (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      expect(await phone.cache.readWallets(_userId), isNotNull);

      final gate = phone.server.walletsGate = Completer<void>();
      final session = _container(tester).read(sessionProvider.notifier);
      unawaited(_container(tester)
          .read(ledgerActionsProvider)
          .refreshAll()
          .catchError((_) {}));
      await session.logout();
      gate.complete();
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(await phone.cache.latestSavedAt(_userId), isNull);
    });

    testWidgets('the next student starts without old or wrong information',
        (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      await _container(tester).read(sessionProvider.notifier).logout();
      await tester.pumpAndSettle();

      phone.server
        ..loginId = 'student-b'
        ..walletsGate = Completer<void>();
      await tester.enterText(
          find.byType(TextFormField).first, 'b@sabanciuniv.edu');
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      await tester.tap(find.text('Log In'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.byType(LoginScreen), findsNothing);
      expect(find.text('₺1.250,00'), findsNothing);
      expect(
        find.text('No campus wallets found for your account.'),
        findsNothing,
      );
      phone.server.walletsGate!.complete();
      await tester.pumpAndSettle();
      expect(await phone.cache.readWallets('student-b'), isNotNull);
    });

    testWidgets('shows progress and sends one request while logging out',
        (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      final gate = phone.server.logoutGate = Completer<void>();
      await _tap(tester, 'Settings');
      await _tap(tester, 'Log Out');
      await tester.tap(find.widgetWithText(FilledButton, 'Log Out'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(_onScreen('Log Out'), findsNothing);
      await tester.tap(find.text('Logging out…'), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlertDialog), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Logged out successfully.'), findsOneWidget);
      expect(phone.server.logouts, 1);
    });

    testWidgets('a session that ended while the app was closed goes to Login',
        (tester) async {
      final phone = _Phone();
      await phone.start(tester);
      phone.server.error = const ApiException(
        message: 'Unauthenticated.',
        statusCode: 401,
      );
      await phone.restart(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Your session expired. Please log in again.'),
          findsOneWidget);
      expect(await phone.cache.latestSavedAt(_userId), isNull);
    });
  });

  test('filters transactions on the device like the backend does', () {
    LedgerTransaction tx(String type, String vendor, String sign) =>
        LedgerTransaction.fromJson(transactionJson(
          id: '$type-$vendor',
          type: type,
          vendor: vendor,
          sign: sign,
          amount: '10.00',
        ));
    final all = TransactionListData(
      filter: 'ALL',
      summary: const MonthlySummary.empty(),
      transactions: [
        tx('DEPOSIT', 'MAIN', '+'),
        tx('ALLOCATION', 'SHUTTLE', ''),
        tx('ALLOCATION', 'PRINTING', ''),
        tx('CARD_TAP', 'SHUTTLE', '-'),
        tx('REFUND', 'SHUTTLE', '+'),
      ],
    );
    List<String> shown(TransactionFilterOption filter) => [
          for (final tx in filterTransactions(all, filter).transactions)
            '${tx.id} ${tx.amountFormatted}',
        ];

    expect(shown(TransactionFilterOption.main), [
      'DEPOSIT-MAIN +₺10,00',
      'ALLOCATION-SHUTTLE -₺10,00',
      'ALLOCATION-PRINTING -₺10,00',
    ]);
    expect(shown(TransactionFilterOption.shuttle), [
      'ALLOCATION-SHUTTLE +₺10,00',
      'CARD_TAP-SHUTTLE -₺10,00',
      'REFUND-SHUTTLE +₺10,00',
    ]);
    expect(shown(TransactionFilterOption.printing), [
      'ALLOCATION-PRINTING +₺10,00',
    ]);
    expect(shown(TransactionFilterOption.cafeteria), isEmpty);
    expect(filterTransactions(all, TransactionFilterOption.all), same(all));
  });
}
