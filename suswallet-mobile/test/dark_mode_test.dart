import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suswallet_mobile/core/storage/session_storage.dart';

import 'fake_repository.dart';

const _signedIn = {'suswallet.auth_token': 'saved-token'};

void main() {
  testWidgets('toggling Dark Mode in Settings saves to SharedPreferences', (
      tester,
      ) async {
    await pumpApp(tester, prefs: _signedIn);

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    final darkModeRow = find.text('Dark Mode');
    await tester.ensureVisible(darkModeRow);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final prefs = container.read(sharedPreferencesProvider);
    expect(prefs.getString('suswallet.theme_mode'), 'dark');
  });

  testWidgets('restores Dark Mode on startup when saved in SharedPreferences', (
      tester,
      ) async {
    await pumpApp(
      tester,
      prefs: {
        ..._signedIn,
        'suswallet.theme_mode': 'dark',
      },
    );

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
  });
}