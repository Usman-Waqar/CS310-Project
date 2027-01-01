import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_repository.dart';

class _ControlledLoginRepository extends FakeRepository {
  _ControlledLoginRepository({this.completer, this.unexpectedError});

  final Completer<void>? completer;
  final Object? unexpectedError;
  int loginCalls = 0;

  @override
  login({
    required String email,
    required String password,
    String deviceName = 'mobile',
  }) async {
    loginCalls++;
    if (unexpectedError != null) throw unexpectedError!;
    if (completer != null) await completer!.future;
    return super.login(
      email: email,
      password: password,
      deviceName: deviceName,
    );
  }
}

void main() {
  testWidgets('pressing Done twice while loading sends only one login request', (
      tester,
      ) async {
    final completer = Completer<void>();
    final repository = _ControlledLoginRepository(completer: completer);

    await pumpApp(tester, repository: repository);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'student@sabanciuniv.edu',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    // First Done closes the keyboard, so focus the password field again.
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(repository.loginCalls, 1);

    completer.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('unexpected login error shows a fallback message', (
      tester,
      ) async {
    final repository = _ControlledLoginRepository(
      unexpectedError: StateError('x'),
    );

    await pumpApp(tester, repository: repository);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'student@sabanciuniv.edu',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.ensureVisible(find.text('Log In'));
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
  });
}