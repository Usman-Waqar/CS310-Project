import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_controller.dart';

/// Tells the screens when they show saved data that could not be refreshed.
final syncStatusProvider = NotifierProvider<SyncStatusController, SyncStatus>(
  SyncStatusController.new,
);

class SyncStatus {
  const SyncStatus({
    this.staleSince = const {},
    this.isOffline = false,
    this.isSyncing = false,
  });

  /// Lists shown from an earlier load whose last refresh failed, with the time
  /// each one was loaded.
  final Map<String, DateTime> staleSince;

  /// The last failed refresh never reached the server.
  final bool isOffline;
  final bool isSyncing;

  bool get isStale => staleSince.isNotEmpty;

  /// Age of the oldest data on screen, so the banner never makes it look
  /// newer than it is.
  DateTime? get lastUpdated => staleSince.isEmpty
      ? null
      : staleSince.values.reduce((a, b) => a.isBefore(b) ? a : b);
}

class SyncStatusController extends Notifier<SyncStatus> {
  @override
  SyncStatus build() {
    ref.watch(sessionUserIdProvider);
    return const SyncStatus();
  }

  void markStale(String resource, DateTime loadedAt, {required bool offline}) {
    state = SyncStatus(
      staleSince: {...state.staleSince, resource: loadedAt},
      isOffline: offline,
      isSyncing: state.isSyncing,
    );
  }

  void markFresh(String resource) {
    if (!state.staleSince.containsKey(resource)) return;
    state = SyncStatus(
      staleSince: {...state.staleSince}..remove(resource),
      isOffline: state.isOffline,
      isSyncing: state.isSyncing,
    );
  }

  void setSyncing(bool value) {
    state = SyncStatus(
      staleSince: state.staleSince,
      isOffline: state.isOffline,
      isSyncing: value,
    );
  }
}
