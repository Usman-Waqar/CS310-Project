import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/core/utils/phone_number.dart';

import 'fake_repository.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};

void main() {
  group('PhoneNumber', () {
    test('accepts valid formats including long international numbers', () {
      const valid = [
        '+90 532 123 45 12',
        '+90-532-123-45-12',
        '+90 (532) 123 45 12',
        '(532) 123-4567',
        '+994 (50) 123-45-67890',
      ];
      for (final number in valid) {
        expect(
          PhoneNumber.isValid(PhoneNumber.normalize(number)),
          isTrue,
          reason: 'Expected "$number" to be valid',
        );
      }
    });

    test('rejects invalid formats and out-of-range digit counts', () {
      const invalid = [
        '-------',
        '+90----532---1234',
        '(12)(34)(56)(7)',
        '+90 () 532 123 45 12',
        '12345',
        '+9053212345123456',
      ];
      for (final number in invalid) {
        expect(
          PhoneNumber.isValid(PhoneNumber.normalize(number)),
          isFalse,
          reason: 'Expected "$number" to be invalid',
        );
      }
    });

    test('normalize converts special spaces and handles null', () {
      expect(PhoneNumber.normalize(null), '');
      expect(
        PhoneNumber.normalize('  +90\u00A0532\u202F123 45 12  '),
        '+90 532 123 45 12',
      );
    });
  });

  testWidgets('Edit profile blocks invalid phone and does not open dialog', (
      tester,
      ) async {
    await pumpApp(tester, prefs: _signedIn);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(1), '-------');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a valid phone number (e.g. +90 532 123 45 12).'),
      findsOneWidget,
    );
    expect(find.text('Save profile changes?'), findsNothing);
  });
}