import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/theme_storage.dart';

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    return ref.watch(themeStorageProvider).themeMode;
  }

  Future<void> setDarkMode(bool isDark) async {
    final next = isDark ? ThemeMode.dark : ThemeMode.light;
    if (state == next) return;
    state = next;
    await ref.read(themeStorageProvider).saveThemeMode(next);
  }

  Future<void> toggle() => setDarkMode(state != ThemeMode.dark);
}