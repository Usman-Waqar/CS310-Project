import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/api/api_client.dart';
import 'core/api/api_exception.dart';
import 'core/sync/connection_changes.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/shell/main_shell.dart';
import 'models/user_profile.dart';
import 'state/session_controller.dart';
import 'state/sync_status_provider.dart';
import 'state/theme_mode_provider.dart';
import 'state/wallet_providers.dart';

class SusWalletApp extends ConsumerStatefulWidget {
  const SusWalletApp({super.key, this.useGoogleFonts = true});

  final bool useGoogleFonts;

  @override
  ConsumerState<SusWalletApp> createState() => _SusWalletAppState();
}

class _SusWalletAppState extends ConsumerState<SusWalletApp>
    with WidgetsBindingObserver {
  // Owned by this widget (not global), so tests can start the app many times.
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  late final StreamSubscription<bool> _connectionChanges;
  Timer? _syncTimer;
  bool _isOnline = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectionChanges = ref
        .read(connectionChangesProvider)
        .listen(_onConnectionChanged, onError: (_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectionChanges.cancel();
    _syncTimer?.cancel();
    super.dispose();
  }

  /// Refreshes when the connection is back. Losing it also tries a refresh,
  /// which fails and shows the offline banner.
  void _onConnectionChanged(bool isOnline) {
    final changed = isOnline != _isOnline;
    _isOnline = isOnline;
    if (!changed && !ref.read(syncStatusProvider).isStale) return;
    // A new connection needs a moment before requests succeed.
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(seconds: 1), _sync);
  }

  /// Also covers a server that was down while the phone stayed online.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ref.read(syncStatusProvider).isStale) {
      _sync();
    }
  }

  void _sync() => unawaited(ref.read(ledgerActionsProvider).syncQuietly());

  /// When the student is signed out for any reason, closes every page, sheet
  /// and dialog above Login, then says why.
  void _onSessionChanged(
      AsyncValue<UserProfile?>? previous,
      AsyncValue<UserProfile?> next,
      ) {
    if (previous?.value == null || next.value != null) return;

    final reason = ref.read(sessionProvider.notifier).takeEndReason();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      final message = switch (reason) {
        SessionEndReason.loggedOut => 'Logged out successfully.',
        SessionEndReason.expired =>
        'Your session expired. Please log in again.',
        SessionEndReason.inactive =>
        'Your SUCard account is currently inactive.',
        null => null,
      };
      if (message == null) return;
      // Shown by the app, so it stays visible after Login replaces the page.
      _messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor:
            reason == SessionEndReason.loggedOut ? null : AppColors.danger,
          ),
        );
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, _onSessionChanged);

    return MaterialApp(
      title: 'SUSWallet',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      theme: AppTheme.light(useGoogleFonts: widget.useGoogleFonts),
      darkTheme: AppTheme.dark(useGoogleFonts: widget.useGoogleFonts),
      themeMode: ref.watch(themeModeProvider),
      home: const SessionGate(),
    );
  }
}

/// Shows Login or the main app depending on the persisted session.
class SessionGate extends ConsumerWidget {
  const SessionGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: session.when(
        skipLoadingOnReload: true,
        data: (user) => user == null ? const LoginScreen() : const MainShell(),
        loading: () => const _SplashScreen(),
        error: (error, _) => _StartupErrorScreen(
          message: describeError(error),
          onRetry: () => ref.invalidate(sessionProvider),
        ),
      ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.headerBackground,
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AppLogo(),
            SizedBox(height: 28),
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.headerBackground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const _AppLogo(),
              const SizedBox(height: 28),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
              const SizedBox(height: 24),
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppLogo extends StatelessWidget {
  const _AppLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: const Icon(
        Icons.credit_card_outlined,
        color: AppColors.navy,
        size: 44,
      ),
    );
  }
}