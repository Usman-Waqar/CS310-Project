import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/features/home/simulation_tools_card.dart';
import 'package:suswallet_mobile/models/transaction.dart';
import 'package:suswallet_mobile/models/wallet.dart';

import 'fake_repository.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};
const _offline = ApiException(message: 'Server is offline.');

/// [FakeRepository] whose wallets and recent transactions can be delayed,
/// fail or come back empty.
class _StatesRepository extends FakeRepository {
  Completer<void>? walletsGate;
  ApiException? walletsError;
  ApiException? recentError;
  bool noWallets = false;

  /// Shuttle default fare sent by the API, e.g. `'30.00'`.
  String? shuttleFare;

  @override
  Future<WalletBundle> wallets() async {
    await walletsGate?.future;
    if (walletsError case final error?) throw error;
    if (noWallets) return const WalletBundle.empty();
    final wallets = await super.wallets();
    final fare = shuttleFare;
    if (fare == null) return wallets;
    final json = wallets.toJson();
    ((json['service_wallets'] as List).first
            as Map)['vendor']['default_tap_price'] =
        fare;
    return WalletBundle.fromJson(json);
  }

  @override
  Future<List<LedgerTransaction>> recentTransactions({int limit = 3}) async {
    if (recentError case final error?) throw error;
    return super.recentTransactions(limit: limit);
  }
}

Finder _homeDeposit() => find.widgetWithText(FilledButton, 'Deposit').first;

bool _enabled(WidgetTester tester, Finder button) =>
    tester.widget<ButtonStyleButton>(button).onPressed != null;

Future<void> _pullToRefresh(WidgetTester tester, Finder from) async {
  await tester.fling(from, const Offset(0, 400), 1000);
  await tester.pumpAndSettle();
}

void main() {
  group('Home', () {
    testWidgets('waits for the wallets before allowing Deposit or Top up', (
      tester,
    ) async {
      final repository = _StatesRepository()..walletsGate = Completer<void>();
      await pumpApp(
        tester,
        prefs: _signedIn,
        repository: repository,
        settle: false,
      );

      expect(find.text('₺0,00'), findsNothing);
      expect(_enabled(tester, _homeDeposit()), isFalse);
      await tester.tap(find.text('Shuttle'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Top up Shuttle'), findsNothing);

      repository.walletsGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('₺1.250,00'), findsOneWidget);
      expect(_enabled(tester, _homeDeposit()), isTrue);
    });

    testWidgets('shows the error with Retry instead of a ₺0,00 balance', (
      tester,
    ) async {
      final repository = _StatesRepository()..walletsError = _offline;
      await pumpApp(tester, prefs: _signedIn, repository: repository);

      expect(find.text('₺0,00'), findsNothing);
      expect(find.text('—'), findsNWidgets(4)); // Main + three services
      expect(find.text('Server is offline.'), findsOneWidget);
      expect(_enabled(tester, _homeDeposit()), isFalse);
      expect(find.text('Simulation tools'), findsOneWidget);

      repository.walletsError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Server is offline.'), findsNothing);
      expect(find.text('₺1.250,00'), findsOneWidget);
      expect(_enabled(tester, _homeDeposit()), isTrue);
    });

    testWidgets('explains when the account has no wallets', (tester) async {
      final repository = _StatesRepository()..noWallets = true;
      await pumpApp(tester, prefs: _signedIn, repository: repository);

      expect(
        find.text('No campus wallets found for your account.'),
        findsOneWidget,
      );
      expect(find.text('₺0,00'), findsNothing);
      expect(_enabled(tester, _homeDeposit()), isFalse);
    });

    testWidgets('a failed pull-to-refresh keeps balances and transactions', (
      tester,
    ) async {
      final repository = _StatesRepository();
      await pumpApp(tester, prefs: _signedIn, repository: repository);

      repository
        ..walletsError = _offline
        ..recentError = _offline;
      await _pullToRefresh(tester, find.text('Main Wallet · Unallocated'));

      expect(find.text('Server is offline.'), findsOneWidget); // SnackBar
      expect(find.text('Retry'), findsNothing);
      expect(find.text('₺1.250,00'), findsOneWidget);
      expect(find.text('Shuttle fare'), findsOneWidget);
      expect(_enabled(tester, _homeDeposit()), isTrue);
    });
  });

  group('Services', () {
    Future<_StatesRepository> openServices(
      WidgetTester tester,
      _StatesRepository repository,
    ) async {
      await pumpApp(tester, prefs: _signedIn, repository: repository);
      await tester.tap(find.text('Services').last);
      await tester.pumpAndSettle();
      return repository;
    }

    testWidgets('shows loading, then the wallets', (tester) async {
      final repository = _StatesRepository()..walletsGate = Completer<void>();
      await pumpApp(
        tester,
        prefs: _signedIn,
        repository: repository,
        settle: false,
      );
      await tester.tap(find.text('Services').last);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Main Wallet'), findsNothing);
      expect(find.text('Top up'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      repository.walletsGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Main Wallet'), findsOneWidget);
      expect(find.text('Top up'), findsNWidgets(3));
    });

    testWidgets('shows the error with Retry, then the wallets', (tester) async {
      final repository = await openServices(
        tester,
        _StatesRepository()..walletsError = _offline,
      );

      expect(find.text('Server is offline.'), findsOneWidget);
      expect(find.text('Top up'), findsNothing);

      repository.walletsError = null;
      await tester.tap(find.text('Retry').first);
      await tester.pumpAndSettle();
      expect(find.text('Server is offline.'), findsNothing);
      expect(find.text('Top up'), findsNWidgets(3));
    });

    testWidgets('Retry also reloads the recent transactions on Home', (
      tester,
    ) async {
      final repository = await openServices(
        tester,
        _StatesRepository()
          ..walletsError = _offline
          ..recentError = _offline,
      );

      repository
        ..walletsError = null
        ..recentError = null;
      await tester.tap(find.text('Retry').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Server is offline.'), findsNothing);
      expect(find.text('Shuttle fare'), findsOneWidget);
    });

    testWidgets('explains when the account has no wallets', (tester) async {
      await openServices(tester, _StatesRepository()..noWallets = true);

      expect(
        find.text('No wallets available for this account yet.'),
        findsOneWidget,
      );
      expect(find.text('Top up'), findsNothing);
    });

    testWidgets('a failed pull-to-refresh keeps the wallets', (tester) async {
      final repository = await openServices(tester, _StatesRepository());

      repository.walletsError = _offline;
      await _pullToRefresh(tester, find.text('Main Wallet'));

      expect(find.text('Server is offline.'), findsOneWidget); // SnackBar
      expect(find.text('Main Wallet'), findsOneWidget);
      expect(find.text('Top up'), findsNWidgets(3));
    });
  });

  group('Simulation tools', () {
    String amountText(WidgetTester tester) => tester
        .widget<TextField>(
          find.descendant(
            of: find.byType(SimulationToolsCard),
            matching: find.byType(TextField),
          ),
        )
        .controller!
        .text;

    testWidgets('switch to the fare from the API once wallets load', (
      tester,
    ) async {
      final repository = _StatesRepository()
        ..walletsGate = Completer<void>()
        ..shuttleFare = '30.00';
      await pumpApp(
        tester,
        prefs: _signedIn,
        repository: repository,
        settle: false,
      );
      await tester.tap(find.text('Simulation tools'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(amountText(tester), '21,50'); // Built-in fallback

      repository.walletsGate!.complete();
      await tester.pumpAndSettle();
      expect(amountText(tester), '30,00');
    });

    testWidgets('keep an amount the student already typed', (tester) async {
      final repository = _StatesRepository()
        ..walletsGate = Completer<void>()
        ..shuttleFare = '30.00';
      await pumpApp(
        tester,
        prefs: _signedIn,
        repository: repository,
        settle: false,
      );
      await tester.tap(find.text('Simulation tools'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(
        find.descendant(
          of: find.byType(SimulationToolsCard),
          matching: find.byType(TextField),
        ),
        '12,00',
      );

      repository.walletsGate!.complete();
      await tester.pumpAndSettle();
      expect(amountText(tester), '12,00');
    });
  });
}
