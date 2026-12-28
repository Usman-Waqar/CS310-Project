import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../models/payment_card.dart';
import '../../models/transaction.dart';
import '../../models/wallet.dart';
import 'local_cache_store.dart';

/// Offline cache in a local SQLite database, one row per wallet, transaction
/// and card. Every row carries the id of the student it belongs to.
///
/// The cache is only a copy of server data, so reading or writing it never
/// throws: a damaged cache behaves like a missing one, and a failed write must
/// not turn a successful request into an error.
class SqfliteCacheStore implements LocalCacheStore {
  SqfliteCacheStore._(this._db);

  static const _fileName = 'suswallet_cache.db';
  static const _version = 1;

  static const _metadata = 'cache_metadata';
  static const _wallets = 'cached_wallets';
  static const _transactions = 'cached_transactions';
  static const _summaries = 'cached_monthly_summaries';
  static const _cards = 'cached_payment_cards';
  static const _tables = [
    _metadata,
    _wallets,
    _transactions,
    _summaries,
    _cards,
  ];

  static const _walletsKey = 'wallets';
  static const _recentKey = 'recent_transactions';
  static const _allKey = 'transactions_all';
  static const _cardsKey = 'payment_cards';

  static const _recentScope = 'RECENT';
  static const _allScope = 'ALL';

  final Database _db;

  /// [factory] and [dbPath] let tests use a database outside a real device.
  static Future<SqfliteCacheStore> open({
    DatabaseFactory? factory,
    String? dbPath,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final path =
        dbPath ?? p.join(await dbFactory.getDatabasesPath(), _fileName);
    final options = OpenDatabaseOptions(version: _version, onCreate: _create);
    try {
      return SqfliteCacheStore._(
        await dbFactory.openDatabase(path, options: options),
      );
    } on DatabaseException {
      if (path == inMemoryDatabasePath) rethrow;
      // A damaged file only holds copies, so start again with an empty one.
      await dbFactory.deleteDatabase(path);
      return SqfliteCacheStore._(
        await dbFactory.openDatabase(path, options: options),
      );
    }
  }

  static Future<void> _create(Database db, int version) async {
    final batch = db.batch()
      ..execute('''
        CREATE TABLE $_metadata (
          user_id TEXT NOT NULL,
          resource_key TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          PRIMARY KEY (user_id, resource_key)
        )''')
      ..execute('''
        CREATE TABLE $_wallets (
          user_id TEXT NOT NULL,
          wallet_id TEXT NOT NULL,
          is_main INTEGER NOT NULL,
          sort_order INTEGER NOT NULL,
          payload_json TEXT NOT NULL,
          PRIMARY KEY (user_id, wallet_id)
        )''')
      ..execute('''
        CREATE TABLE $_transactions (
          user_id TEXT NOT NULL,
          scope TEXT NOT NULL,
          tx_id TEXT NOT NULL,
          sort_order INTEGER NOT NULL,
          payload_json TEXT NOT NULL,
          PRIMARY KEY (user_id, scope, tx_id)
        )''')
      ..execute('''
        CREATE TABLE $_summaries (
          user_id TEXT NOT NULL PRIMARY KEY,
          payload_json TEXT NOT NULL
        )''')
      ..execute('''
        CREATE TABLE $_cards (
          user_id TEXT NOT NULL,
          card_id TEXT NOT NULL,
          sort_order INTEGER NOT NULL,
          payload_json TEXT NOT NULL,
          PRIMARY KEY (user_id, card_id)
        )''');
    await batch.commit(noResult: true);
  }

  // ------------------------------------------------------------- Wallets --

  @override
  Future<CachedEntry<WalletBundle>?> readWallets(String userId) async {
    final entry = await _readList(
      userId,
      _walletsKey,
      _wallets,
      Wallet.fromJson,
    );
    if (entry == null) return null;
    Wallet? main;
    final services = <Wallet>[];
    for (final wallet in entry.data) {
      if (wallet.isMain) {
        main = wallet;
      } else {
        services.add(wallet);
      }
    }
    return CachedEntry(
      data: WalletBundle(main: main, services: services),
      savedAt: entry.savedAt,
    );
  }

  @override
  Future<void> writeWallets(
    String userId,
    WalletBundle wallets,
    DateTime savedAt,
  ) =>
      _write(userId, _walletsKey, savedAt, (txn) async {
        await _deleteRows(txn, _wallets, userId);
        for (final (index, wallet)
            in [?wallets.main, ...wallets.services].indexed) {
          await _insert(txn, _wallets, {
            'user_id': userId,
            'wallet_id': wallet.id,
            'is_main': wallet.isMain ? 1 : 0,
            'sort_order': index,
            'payload_json': jsonEncode(wallet.toJson()),
          });
        }
      });

  // -------------------------------------------------------- Transactions --

  @override
  Future<CachedEntry<List<LedgerTransaction>>?> readRecentTransactions(
    String userId,
  ) =>
      _readList(
        userId,
        _recentKey,
        _transactions,
        LedgerTransaction.fromJson,
        scope: _recentScope,
      );

  @override
  Future<void> writeRecentTransactions(
    String userId,
    List<LedgerTransaction> transactions,
    DateTime savedAt,
  ) =>
      _write(
        userId,
        _recentKey,
        savedAt,
        (txn) => _replaceTransactions(txn, userId, _recentScope, transactions),
      );

  @override
  Future<CachedEntry<TransactionListData>?> readAllTransactions(
    String userId,
  ) async {
    final entry = await _readList(
      userId,
      _allKey,
      _transactions,
      LedgerTransaction.fromJson,
      scope: _allScope,
    );
    if (entry == null) return null;
    return CachedEntry(
      data: TransactionListData(
        filter: _allScope,
        summary: await _readSummary(userId),
        transactions: entry.data,
      ),
      savedAt: entry.savedAt,
    );
  }

  Future<MonthlySummary> _readSummary(String userId) async {
    try {
      final rows = await _db.query(
        _summaries,
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      final json = rows.isEmpty ? null : _decode(rows.first['payload_json']);
      if (json != null) return MonthlySummary.fromJson(json);
    } on DatabaseException {
      // Falls through to the empty summary.
    }
    return const MonthlySummary.empty();
  }

  @override
  Future<void> writeAllTransactions(
    String userId,
    TransactionListData data,
    DateTime savedAt,
  ) =>
      _write(userId, _allKey, savedAt, (txn) async {
        await _replaceTransactions(txn, userId, _allScope, data.transactions);
        await _insert(txn, _summaries, {
          'user_id': userId,
          'payload_json': jsonEncode(data.summary.toJson()),
        });
      });

  Future<void> _replaceTransactions(
    Transaction txn,
    String userId,
    String scope,
    List<LedgerTransaction> transactions,
  ) async {
    await _deleteRows(txn, _transactions, userId, scope: scope);
    final batch = txn.batch();
    for (final (index, transaction) in transactions.indexed) {
      batch.insert(
        _transactions,
        {
          'user_id': userId,
          'scope': scope,
          'tx_id': transaction.id,
          'sort_order': index,
          'payload_json': jsonEncode(transaction.toJson()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  // ------------------------------------------------------- Payment cards --

  @override
  Future<CachedEntry<List<PaymentCard>>?> readPaymentCards(String userId) =>
      _readList(userId, _cardsKey, _cards, PaymentCard.fromJson);

  @override
  Future<void> writePaymentCards(
    String userId,
    List<PaymentCard> cards,
    DateTime savedAt,
  ) =>
      _write(userId, _cardsKey, savedAt, (txn) async {
        await _deleteRows(txn, _cards, userId);
        for (final (index, card) in cards.indexed) {
          await _insert(txn, _cards, {
            'user_id': userId,
            'card_id': card.id,
            'sort_order': index,
            'payload_json': jsonEncode(card.toJson()),
          });
        }
      });

  // ------------------------------------------------------------ Clearing --

  @override
  Future<DateTime?> latestSavedAt(String userId) async {
    try {
      final rows = await _db.query(
        _metadata,
        columns: ['updated_at'],
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      DateTime? latest;
      for (final row in rows) {
        final savedAt = _parseTime(row['updated_at']);
        if (savedAt == null) continue;
        if (latest == null || savedAt.isAfter(latest)) latest = savedAt;
      }
      return latest;
    } on DatabaseException {
      return null;
    }
  }

  @override
  Future<void> clearUser(String userId) => _db.transaction((txn) async {
        for (final table in _tables) {
          await _deleteRows(txn, table, userId);
        }
      });

  @override
  Future<void> clearAll() => _db.transaction((txn) async {
        for (final table in _tables) {
          await txn.delete(table);
        }
      });

  @override
  Future<void> close() => _db.close();

  // ------------------------------------------------------------- Helpers --

  /// Reads the saved rows in order and skips damaged ones. Returns `null` if
  /// nothing was saved, or if rows exist but none of them can be read.
  Future<CachedEntry<List<T>>?> _readList<T>(
    String userId,
    String resourceKey,
    String table,
    T Function(Map<String, dynamic> json) fromJson, {
    String? scope,
  }) async {
    try {
      final metadata = await _db.query(
        _metadata,
        columns: ['updated_at'],
        where: 'user_id = ? AND resource_key = ?',
        whereArgs: [userId, resourceKey],
      );
      final savedAt =
          metadata.isEmpty ? null : _parseTime(metadata.first['updated_at']);
      if (savedAt == null) return null;

      final rows = await _db.query(
        table,
        columns: ['payload_json'],
        where: scope == null ? 'user_id = ?' : 'user_id = ? AND scope = ?',
        whereArgs: [userId, ?scope],
        orderBy: 'sort_order',
      );
      final items = <T>[];
      for (final row in rows) {
        final json = _decode(row['payload_json']);
        if (json != null) items.add(fromJson(json));
      }
      if (rows.isNotEmpty && items.isEmpty) return null;
      return CachedEntry(data: items, savedAt: savedAt);
    } on DatabaseException {
      return null;
    }
  }

  /// Runs [replaceRows] and updates the save time in one database transaction,
  /// so a failure leaves the previous cache untouched.
  Future<void> _write(
    String userId,
    String resourceKey,
    DateTime savedAt,
    Future<void> Function(Transaction txn) replaceRows,
  ) async {
    try {
      await _db.transaction((txn) async {
        await replaceRows(txn);
        await _insert(txn, _metadata, {
          'user_id': userId,
          'resource_key': resourceKey,
          'updated_at': savedAt.toUtc().toIso8601String(),
        });
      });
    } on DatabaseException {
      // For example a full disk. The app still has the fresh data in memory.
    }
  }

  static Future<void> _insert(
    Transaction txn,
    String table,
    Map<String, Object?> row,
  ) =>
      txn.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);

  static Future<void> _deleteRows(
    Transaction txn,
    String table,
    String userId, {
    String? scope,
  }) =>
      txn.delete(
        table,
        where: scope == null ? 'user_id = ?' : 'user_id = ? AND scope = ?',
        whereArgs: [userId, ?scope],
      );

  static DateTime? _parseTime(Object? value) =>
      DateTime.tryParse(value?.toString() ?? '')?.toLocal();

  static Map<String, dynamic>? _decode(Object? payload) {
    try {
      final json = jsonDecode(payload.toString());
      return json is Map ? Map<String, dynamic>.from(json) : null;
    } on FormatException {
      return null;
    }
  }
}
