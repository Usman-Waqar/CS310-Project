import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_controller.dart';

/// Bottom navigation tabs, in the order shown in the wireframes.
enum ShellTab { home, services, transactions, settings }

final shellTabProvider = NotifierProvider<ShellTabController, ShellTab>(
  ShellTabController.new,
);

class ShellTabController extends Notifier<ShellTab> {
  /// Back to Home whenever a student signs in or out, whatever the reason.
  @override
  ShellTab build() {
    ref.watch(sessionUserIdProvider);
    return ShellTab.home;
  }

  void select(ShellTab tab) => state = tab;
}
