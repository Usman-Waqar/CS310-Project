import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session_storage.dart';

final themeStorageProvider = Provider<ThemeStorage>(
      (ref) => ThemeStorage(ref.watch(sharedPreferencesProvider)),
);

/// Persists the student's light/dark theme choice in SharedPreferences.
class ThemeStorage {
  ThemeStorage(this._prefs);

  final SharedPreferences _prefs;

  static const key = 'suswallet.theme_mode';

  ThemeMode get themeMode {
    final value = _prefs.readString(key);
    return value == 'dark' ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> saveThemeMode(ThemeMode mode) {
    final serialized = mode == ThemeMode.dark ? 'dark' : 'light';
    return _prefs.setString(key, serialized);
  }
}