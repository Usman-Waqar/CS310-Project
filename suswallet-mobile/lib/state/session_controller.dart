import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';
import '../core/storage/local_cache_store.dart';
import '../core/storage/session_storage.dart';
import '../core/storage/ui_state_storage.dart';
import '../data/suswallet_repository.dart';
import '../models/user_profile.dart';

/// The signed-in student, or `null` when logged out.
final sessionProvider =
    AsyncNotifierProvider<SessionController, UserProfile?>(
  SessionController.new,
);

/// Only changes when a different student signs in or out, so data providers
/// can depend on it without refetching on every profile edit.
final sessionUserIdProvider = Provider<String?>(
  (ref) => ref.watch(sessionProvider.select((session) => session.value?.id)),
);

class SessionController extends AsyncNotifier<UserProfile?> {
  SessionStorage get _storage => ref.read(sessionStorageProvider);
  SusWalletRepository get _repository => ref.read(repositoryProvider);

  SessionEndReason? _endReason;

  /// Deleting the previous student's data. The next login waits for it, so it
  /// can never delete the new student's data.
  Future<void> _pendingClear = Future.value();

  /// Why the last session ended, or `null`. Returned only once, so a later
  /// session never shows an old message.
  SessionEndReason? takeEndReason() {
    final reason = _endReason;
    _endReason = null;
    return reason;
  }

  @override
  Future<UserProfile?> build() async {
    ref.read(apiClientProvider).onSessionRevoked = _handleSessionRevoked;

    if (_storage.token == null) return null;

    // Open the app at once with the saved profile, also when offline. The
    // server then confirms the session in the background.
    final cached = _storage.cachedUser;
    if (cached != null) {
      unawaited(_confirmSession());
      return cached;
    }

    try {
      final user = await _repository.me();
      await _storage.saveUser(user);
      return user;
    } on ApiException catch (error) {
      if (!_endsSession(error)) rethrow;
      await _clearLocalData();
      return null;
    }
  }

  static bool _endsSession(ApiException error) =>
      error.isUnauthorized || error.statusCode == 403;

  Future<void> _confirmSession() async {
    // Let build() finish first, or it would replace the fresh profile.
    await Future<void>.microtask(() {});
    if (!ref.mounted) return;
    await future;
    try {
      await refreshProfile();
    } on ApiException catch (error) {
      if (!ref.mounted || !_endsSession(error)) return;
      _handleSessionRevoked(
        error.isUnauthorized
            ? SessionEndReason.expired
            : SessionEndReason.inactive,
      );
    } catch (_) {
      // Keep the saved profile.
    }
  }

  /// Throws [ApiException] on failure; the login screen shows the message.
  Future<void> login({required String email, required String password}) async {
    _endReason = null;
    await _pendingClear;
    final result = await _repository.login(
      email: email.trim().toLowerCase(),
      password: password,
    );
    // Anything still saved belongs to an earlier session.
    await _clearLocalData();
    await _storage.saveToken(result.token);
    await _storage.saveUser(result.user);
    state = AsyncData(result.user);
  }

  Future<void> refreshProfile() async => updateUser(await _repository.me());

  /// Ignored if this student has logged out in the meantime.
  void updateUser(UserProfile user) {
    if (!ref.mounted || state.value?.id != user.id) return;
    _storage.saveUser(user);
    state = AsyncData(user);
  }

  void _handleSessionRevoked(SessionEndReason reason) {
    if (state.value == null) return;
    _endSession(reason);
  }

  Future<void> logout() async {
    try {
      await _repository.logout();
    } catch (_) {
      // Clear local session even if the server is unreachable.
    }
    // Already logged out by an expired session while waiting: keep that reason.
    if (state.value != null) _endSession(SessionEndReason.loggedOut);
    await _pendingClear;
  }

  /// Signs out first and deletes second: responses that arrive now are
  /// ignored, so they can't save anything again after the deletion.
  void _endSession(SessionEndReason reason) {
    _endReason = reason;
    state = const AsyncData(null);
    _pendingClear = _clearLocalData();
  }

  /// Deletes everything saved for the student who is signing out.
  Future<void> _clearLocalData() => Future.wait([
        _storage.clear(),
        ref.read(uiStateStorageProvider).clear(),
        // Rows carry the student's id, so even if this fails nobody else can
        // see them. It must not block logging in or out.
        ref.read(localCacheStoreProvider).clearAll().catchError((_) {}),
      ]);
}

