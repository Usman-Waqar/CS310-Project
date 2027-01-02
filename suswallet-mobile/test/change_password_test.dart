import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/core/api/api_exception.dart';
import 'package:suswallet_mobile/features/settings/change_password_screen.dart';

import 'fake_repository.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};

class _RecordingPasswordRepository extends FakeRepository {
  _RecordingPasswordRepository({this.error});

  final ApiException? error;
  final calls = <(String, String)>[];

  @override
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    calls.add((currentPassword, newPassword));
    if (error case final err?) throw err;
    return super.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }
}

Future<void> _openChangePassword(WidgetTester tester) async {
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('SUCard & Security'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Change password'));
  await tester.pumpAndSettle();
}

Future<void> _pressUpdate(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Update password'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Update password'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'shows mismatch error for different passwords and opens confirmation when matching',
    (tester) async {
      await pumpApp(tester, prefs: _signedIn);
      await _openChangePassword(tester);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'password123');
      await tester.enterText(fields.at(1), 'newpass123');
      await tester.enterText(fields.at(2), 'different123');
      await _pressUpdate(tester);

      expect(find.text('Passwords do not match.'), findsOneWidget);
      expect(find.text('Change password?'), findsNothing);

      await tester.enterText(fields.at(2), 'newpass123');
      await _pressUpdate(tester);

      expect(find.text('Passwords do not match.'), findsNothing);
      expect(find.text('Change password?'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Update'), findsOneWidget);
    },
  );

  testWidgets(
    'cancelling confirmation skips submit and confirming updates password',
    (tester) async {
      final repository = _RecordingPasswordRepository();
      await pumpApp(tester, prefs: _signedIn, repository: repository);
      await _openChangePassword(tester);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'password123');
      await tester.enterText(fields.at(1), 'newpass123');
      await tester.enterText(fields.at(2), 'newpass123');
      await _pressUpdate(tester);

      expect(find.text('Change password?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repository.calls, isEmpty);
      expect(find.byType(ChangePasswordScreen), findsOneWidget);

      await _pressUpdate(tester);
      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();

      expect(repository.calls, [('password123', 'newpass123')]);
      expect(find.text('Password changed successfully.'), findsOneWidget);
      expect(find.byType(ChangePasswordScreen), findsNothing);
      expect(find.text('SUCard & Security'), findsOneWidget);
    },
  );

  testWidgets(
    'validates minimum length and shows API error on failed update',
    (tester) async {
      final repository = _RecordingPasswordRepository(
        error: const ApiException(
          message: 'Current password is incorrect.',
          statusCode: 422,
          errorCode: 'INVALID_CURRENT_PASSWORD',
        ),
      );
      await pumpApp(tester, prefs: _signedIn, repository: repository);
      await _openChangePassword(tester);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'password123');
      await tester.enterText(fields.at(1), 'short');
      await tester.enterText(fields.at(2), 'short');
      await _pressUpdate(tester);

      expect(find.text('Use at least 8 characters.'), findsOneWidget);
      expect(find.text('Change password?'), findsNothing);

      await tester.enterText(fields.at(0), 'wrongpass');
      await tester.enterText(fields.at(1), 'newpass123');
      await tester.enterText(fields.at(2), 'newpass123');
      await _pressUpdate(tester);

      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();

      expect(find.text('Current password is incorrect.'), findsOneWidget);
      expect(find.byType(ChangePasswordScreen), findsOneWidget);
    },
  );
}
