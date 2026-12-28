import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../core/storage/local_cache_store.dart';
import '../data/suswallet_repository.dart';
import 'session_controller.dart';
import 'sync_status_provider.dart';

/// Data of the signed-in student that is also saved on the device.
///
/// Saved data is shown at once, even offline, and refreshed in the background.
/// If that refresh fails the saved data stays on screen and
/// [syncStatusProvider] reports it as out of date.
///
/// Use these with `autoDispose` providers: logging out then drops the data, so
/// the next student never starts with values of the previous one.
abstract class CachedController<T> extends AsyncNotifier<T> {
  /// Name of this list in [SyncStatus.staleSince].
  @protected
  String get resource;

  @protected
  T get signedOutValue;

  @protected
  Future<T> fetch();

  @protected
  Future<CachedEntry<T>?> readCache(String userId);

  @protected
  Future<void> writeCache(String userId, T data, DateTime loadedAt);

  @protected
  SusWalletRepository get repository => ref.read(repositoryProvider);

  @protected
  LocalCacheStore get cache => ref.read(localCacheStoreProvider);

  /// Increased by every load and every change. A slow response whose number is
  /// no longer the latest is ignored, so it can't undo a newer balance.
  int _version = 0;

  /// When the data on screen came from the server.
  DateTime? _loadedAt;

  @override
  Future<T> build() async {
    final userId = ref.watch(sessionUserIdProvider);
    final version = beginChange();
    _loadedAt = null;
    if (userId == null) return signedOutValue;

    final cached = await readCache(userId);
    if (cached != null && isCurrent(userId, version)) {
      _loadedAt = cached.savedAt;
      unawaited(_refreshAfterBuild(version));
      return cached.data;
    }

    try {
      final data = await fetch();
      if (isCurrent(userId, version)) {
        _save(userId, data);
        return data;
      }
      return _newerValue ?? data;
    } catch (_) {
      final newer = _newerValue;
      if (newer != null) return newer;
      rethrow;
    }
  }

  /// Value set by a change that finished while [build] was still loading.
  T? get _newerValue => ref.mounted ? state.value : null;

  Future<void> _refreshAfterBuild(int version) async {
    // Let build() finish first; otherwise its saved data would replace the
    // fresh response.
    await Future<void>.microtask(() {});
    if (!ref.mounted) return;
    await future;
    if (!ref.mounted || _version != version) return;
    await refresh().catchError((_) {});
  }

  /// Loads the data from the server again.
  ///
  /// Throws if that fails. Data that is already on screen stays there and is
  /// marked as out of date; without any data the state becomes the error.
  Future<void> refresh() async {
    final userId = ref.read(sessionUserIdProvider);
    if (userId == null) return;
    final version = beginChange();
    if (!state.hasValue) state = AsyncLoading<T>();
    try {
      final data = await fetch();
      if (isCurrent(userId, version)) show(userId, data);
    } catch (error, stackTrace) {
      if (!isCurrent(userId, version)) return;
      if (state.hasValue) {
        markStale(error);
      } else {
        state = AsyncError<T>(error, stackTrace);
      }
      rethrow;
    }
  }

  /// Starts a load or change that replaces everything started before it.
  @protected
  int beginChange() => ++_version;

  /// Whether [userId] is still signed in and nothing newer has started.
  @protected
  bool isCurrent(String userId, int version) =>
      ref.mounted &&
      _version == version &&
      ref.read(sessionUserIdProvider) == userId;

  /// Shows and saves [data] that was just returned by the server.
  @protected
  void show(String userId, T data) {
    state = AsyncData(data);
    _save(userId, data);
  }

  /// Shows and saves [data] changed on the device after the server accepted a
  /// change. The rest of the list is still as old as before.
  @protected
  void showLocalChange(String userId, T data) {
    state = AsyncData(data);
    unawaited(writeCache(userId, data, _loadedAt ??= DateTime.now()));
  }

  /// Reports the data on screen as out of date because of [error].
  @protected
  void markStale(Object error) =>
      ref.read(syncStatusProvider.notifier).markStale(
        resource,
        _loadedAt ?? DateTime.now(),
        offline: error is ApiException && error.isNetworkError,
      );

  void _save(String userId, T data) {
    final loadedAt = _loadedAt = DateTime.now();
    unawaited(writeCache(userId, data, loadedAt));
    ref.read(syncStatusProvider.notifier).markFresh(resource);
  }
}
