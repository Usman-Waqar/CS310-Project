import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/storage/local_cache_store.dart';
import 'core/storage/session_storage.dart';
import 'core/storage/sqflite_cache_store.dart';
import 'core/sync/connection_changes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );

  final prefs = await SharedPreferences.getInstance();
  final cache = await _openCache();

  runApp(
    ProviderScope(
      // Failed API calls surface immediately with a Retry button instead of
      // Riverpod's default silent exponential retries.
      retry: (retryCount, error) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localCacheStoreProvider.overrideWithValue(cache),
        connectionChangesProvider.overrideWithValue(deviceConnectionChanges()),
      ],
      child: const SusWalletApp(),
    ),
  );
}

/// Without a working database the app still runs, only without saved data.
Future<LocalCacheStore> _openCache() async {
  if (kIsWeb) return InMemoryCacheStore();
  try {
    return await SqfliteCacheStore.open();
  } catch (_) {
    return InMemoryCacheStore();
  }
}
