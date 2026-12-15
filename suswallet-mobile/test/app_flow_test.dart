import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/features/auth/login_screen.dart';
import 'package:suswallet_mobile/features/home/simulation_tools_card.dart';

import 'fake_repository.dart';

void main() {
  testWidgets('shows Login when no session is stored', (tester) async {
    await pumpApp(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('validates university email before calling the API',
          (tester) async {
        await pumpApp(tester);

        await tester.enterText(find.byType(TextFormField).first, 'me@gmail.com');
        await tester.enterText(find.byType(TextFormField).last, 'password123');
        await tester.tap(find.text('Log In'));
        await tester.pumpAndSettle();

        expect(
          find.text('Only @sabanciuniv.edu accounts are supported.'),
          findsOneWidget,
        );
        expect(find.byType(LoginScreen), findsOneWidget);
      });

  testWidgets('shows the API error for wrong credentials', (tester) async {
    await pumpApp(tester);

    await tester.enterText(
        find.byType(TextFormField).first, 'student@sabanciuniv.edu');
    await tester.enterText(find.byType(TextFormField).last, 'wrong-pass');
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    expect(find.text('Invalid university email or password.'), findsOneWidget);
  });

  testWidgets('logs in, shows balances, and deposits into the Main Wallet',
          (tester) async {
        final repository = await pumpApp(tester);

        await tester.enterText(
            find.byType(TextFormField).first, 'student@sabanciuniv.edu');
        await tester.enterText(find.byType(TextFormField).last, 'password123');
        await tester.tap(find.text('Log In'));
        await tester.pumpAndSettle();

        // Home dashboard with the wireframe balances.
        expect(find.text('Student Name'), findsOneWidget);
        expect(find.text('₺1.250,00'), findsOneWidget);
        expect(find.text('₺85,50'), findsOneWidget);
        expect(find.text('Shuttle fare'), findsOneWidget);

        // Deposit pop-up with the default ₺250 quick amount.
        await tester.tap(find.text('Deposit').first);
        await tester.pumpAndSettle();
        expect(find.text('New Main Wallet balance'), findsOneWidget);
        expect(find.text('₺1.500,00'), findsOneWidget);

        await tester.tap(find.text('Deposit ₺250,00'));
        await tester.pumpAndSettle();

        expect(repository.deposits, [25000]);
        expect(find.text('₺1.500,00'), findsOneWidget);
        expect(find.text('New Main Wallet balance'), findsNothing);
      });

  testWidgets('restores a saved session and tops up from Services',
          (tester) async {
        final repository = await pumpApp(
          tester,
          prefs: {'suswallet.auth_token': 'saved-token'},
        );

        expect(find.byType(LoginScreen), findsNothing);
        await tester.tap(find.text('Services'));
        await tester.pumpAndSettle();
        expect(find.text('Locked to shuttle vendor'), findsOneWidget);

        // Shuttle "Top up" opens the pop-up with the default ₺50 amount.
        await tester.tap(find.text('Top up').first);
        await tester.pumpAndSettle();
        expect(find.text('Top up Shuttle'), findsNWidgets(2));
        expect(find.text('₺135,50'), findsOneWidget); // Shuttle after

        await tester.tap(find.text('Top up Shuttle').last);
        await tester.pumpAndSettle();

        expect(repository.allocations, [('SHUTTLE', 5000)]);
        expect(find.text('₺1.200,00'), findsOneWidget);
      });

  testWidgets('Transactions tab filters, shows summary, and is read-only',
          (tester) async {
        final repository = await pumpApp(
          tester,
          prefs: {'suswallet.auth_token': 'saved-token'},
        );

        // "See all" on Home jumps to the Transactions tab.
        await tester.tap(find.text('See all'));
        await tester.pumpAndSettle();

        expect(find.text('Deposited this month'), findsOneWidget);
        expect(find.text('+₺500,00'), findsWidgets);
        expect(find.text('Card deposit'), findsOneWidget);
        expect(find.byTooltip('Remove transaction'), findsNothing);

        // Filter by Shuttle hides Main deposit.
        await tester.tap(find.text('Shuttle').last);
        await tester.pumpAndSettle();
        expect(find.text('Card deposit'), findsNothing);
        expect(find.text('Shuttle fare'), findsWidgets);
        expect(find.byTooltip('Remove transaction'), findsNothing);

        // Failed pull-to-refresh keeps the loaded list and shows a SnackBar.
        repository.transactionsError = const ApiException(
          message: 'Could not refresh transactions.',
        );
        await tester.fling(
          find.text('Deposited this month'),
          const Offset(0, 300),
          1000,
        );
        await tester.pumpAndSettle();

        expect(find.text('Shuttle fare'), findsWidgets);
        expect(find.text('Could not refresh transactions.'), findsOneWidget);
      });

  testWidgets('Settings tab navigates to Profile, Edit profile, and Security',
          (tester) async {
        await pumpApp(tester, prefs: {'suswallet.auth_token': 'saved-token'});

        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        expect(find.text('SUCard & Security'), findsOneWidget);

        // Open Profile -> Edit profile and verify validation + confirmation dialog.
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit profile'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextFormField).first, 'A');
        await tester.ensureVisible(find.text('Save changes'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byType(TextFormField).first);
        await tester.pumpAndSettle();
        expect(
          find.text('Full name must be at least 2 characters.'),
          findsOneWidget,
        );

        await tester.enterText(find.byType(TextFormField).first, 'Usman Khan');
        await tester.ensureVisible(find.text('Save changes'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();
        expect(find.text('Save profile changes?'), findsOneWidget);

        await tester.tap(find.text('Confirm'));
        await tester.pumpAndSettle();
        expect(find.text('Usman Khan'), findsOneWidget);
      });

  testWidgets('Simulation tools: typed amount, ₺1 arrows, tap and refund',
          (tester) async {
        final repository =
        await pumpApp(tester, prefs: {'suswallet.auth_token': 'saved-token'});

        await tester.tap(find.text('Simulation tools'));
        await tester.pumpAndSettle();

        final amountField = find.descendant(
          of: find.byType(SimulationToolsCard),
          matching: find.byType(TextField),
        );
        String amountText() =>
            tester.widget<TextField>(amountField).controller!.text;

        // Starts at the Shuttle vendor's default fare.
        expect(amountText(), '21,50');

        // Arrows change the amount by ₺1.
        await tester.ensureVisible(find.byTooltip('Increase by ₺1'));
        await tester.tap(find.byTooltip('Increase by ₺1'));
        await tester.pump();
        expect(amountText(), '22,50');
        await tester.tap(find.byTooltip('Decrease by ₺1'));
        await tester.tap(find.byTooltip('Decrease by ₺1'));
        await tester.pump();
        expect(amountText(), '20,50');

        // Only numbers are accepted when typing.
        await tester.enterText(amountField, '12a');
        await tester.pump();
        expect(amountText(), '20,50');

        // Over the backend limit: inline error and Tap card disabled.
        await tester.enterText(amountField, '6000');
        await tester.pump();
        expect(find.text('A single tap can be at most ₺5.000.'), findsOneWidget);
        final tapButton = find.widgetWithText(FilledButton, 'Tap card');
        expect(tester.widget<FilledButton>(tapButton).onPressed, isNull);

        // Any typed amount can be charged; arrows continue from it.
        await tester.enterText(amountField, '37,25');
        await tester.pump();
        await tester.tap(find.byTooltip('Increase by ₺1'));
        await tester.pump();
        expect(amountText(), '38,25');

        await tester.ensureVisible(tapButton);
        await tester.tap(tapButton);
        await tester.pumpAndSettle();
        expect(repository.taps, [('SHUTTLE', 3825)]);
        expect(find.text('₺47,25'), findsWidgets); // 85,50 - 38,25

        await tester.ensureVisible(find.text('Refund last tap'));
        await tester.tap(find.text('Refund last tap'));
        await tester.pumpAndSettle();
        expect(repository.refunds, 1);
        expect(find.text('₺85,50'), findsWidgets);
      });
}