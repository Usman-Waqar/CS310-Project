import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/ui_state_storage.dart';
import 'session_controller.dart';

/// Bottom navigation tabs, in the order shown in the wireframes.
enum ShellTab { home, services, transactions, settings }

final shellTabProvider = NotifierProvider<ShellTabController, ShellTab>(
  ShellTabController.new,
);

class ShellTabController extends Notifier<ShellTab> {
  /// Reopens the student's last tab. Signing out deletes it, so the next
  /// sign-in starts on Home.
  @override
  ShellTab build() {
    final userId = ref.watch(sessionUserIdProvider);
    if (userId == null) return ShellTab.home;
    return ref.read(uiStateStorageProvider).readTab(userId);
  }

  void select(ShellTab tab) {
    state = tab;
    final userId = ref.read(sessionUserIdProvider);
    if (userId == null) return;
    unawaited(ref.read(uiStateStorageProvider).saveTab(userId, tab));
  }
}
