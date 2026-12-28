import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Emits `true` when the device gets a connection and `false` when it loses it.
/// Silent by default (tests); `main()` overrides it with
/// [deviceConnectionChanges].
final connectionChangesProvider = Provider<Stream<bool>>(
  (ref) => const Stream.empty(),
);

Stream<bool> deviceConnectionChanges() => Connectivity()
    .onConnectivityChanged
    .map((results) =>
        results.any((result) => result != ConnectivityResult.none))
    .distinct();
