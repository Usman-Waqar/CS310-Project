import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../state/shell_tab.dart';
import '../../state/transactions_provider.dart';
import 'session_storage.dart';

final uiStateStorageProvider = Provider<UiStateStorage>(
  (ref) => UiStateStorage(ref.watch(sharedPreferencesProvider)),
);

/// Remembers the last bottom tab and Transactions filter, so the app reopens
/// where the student left it. The values belong to one student only.
class UiStateStorage {
  UiStateStorage(this._prefs);

  final SharedPreferences _prefs;

  static const ownerKey = 'suswallet.ui_state_user_id';
  static const tabKey = 'suswallet.last_tab';
  static const filterKey = 'suswallet.last_tx_filter';

  ShellTab readTab(String userId) {
    final saved = _read(userId, tabKey);
    return ShellTab.values.firstWhere(
      (tab) => tab.name == saved,
      orElse: () => ShellTab.home,
    );
  }

  Future<void> saveTab(String userId, ShellTab tab) =>
      _save(userId, tabKey, tab.name);

  TransactionFilterOption readTransactionFilter(String userId) {
    final saved = _read(userId, filterKey);
    return TransactionFilterOption.values.firstWhere(
      (option) => option.code == saved,
      orElse: () => TransactionFilterOption.all,
    );
  }

  Future<void> saveTransactionFilter(
    String userId,
    TransactionFilterOption filter,
  ) =>
      _save(userId, filterKey, filter.code);

  Future<void> clear() => Future.wait([
        _prefs.remove(ownerKey),
        _prefs.remove(tabKey),
        _prefs.remove(filterKey),
      ]);

  String? _read(String userId, String key) =>
      _prefs.readString(ownerKey) == userId ? _prefs.readString(key) : null;

  Future<void> _save(String userId, String key, String value) async {
    // Never mix a new student's choice with the previous student's.
    if (_prefs.readString(ownerKey) != userId) await clear();
    await Future.wait([
      _prefs.setString(ownerKey, userId),
      _prefs.setString(key, value),
    ]);
  }
}
