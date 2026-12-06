import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

class OfflineAnalysisRecord {
  final String id;
  final Map<String, dynamic> data;
  final String syncState;

  const OfflineAnalysisRecord({
    required this.id,
    required this.data,
    required this.syncState,
  });
}

class OfflineChildProfileRecord {
  final String id;
  final Map<String, dynamic> data;
  final String syncState;

  const OfflineChildProfileRecord({
    required this.id,
    required this.data,
    required this.syncState,
  });
}

class OfflineAnalysisStore {
  static const _databaseName = 'siaga_gizi.db';
  static const _databaseKeyName = 'siaga_gizi_database_key';

  final FlutterSecureStorage _secureStorage;
  Database? _database;
  Future<Database>? _openingDatabase;

  OfflineAnalysisStore({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  String newRecordId() {
    final random = Random.secure();
    return List<int>.generate(16, (_) => random.nextInt(256))
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Future<Database> get _db async {
    if (_database != null) return _database!;

    final openingDatabase = _openingDatabase;
    if (openingDatabase != null) return openingDatabase;

    final future = _openDatabase();
    _openingDatabase = future;
    try {
      _database = await future;
      return _database!;
    } catch (_) {
      _openingDatabase = null;
      rethrow;
    }
  }

  Future<Database> _openDatabase() async {
    final password = await _databasePassword();
    final databasePath = join(await getDatabasesPath(), _databaseName);
    return openDatabase(
      databasePath,
      password: password,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE analysis_history (
            user_id TEXT NOT NULL,
            record_id TEXT NOT NULL,
            data_json TEXT NOT NULL,
            sync_state TEXT NOT NULL,
            PRIMARY KEY (user_id, record_id)
          )
        ''');
        await _createChildProfilesTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createChildProfilesTable(db);
        }
      },
    );
  }

  Future<void> _createChildProfilesTable(DatabaseExecutor db) {
    return db.execute('''
      CREATE TABLE child_profiles (
        user_id TEXT NOT NULL,
        profile_id TEXT NOT NULL,
        data_json TEXT NOT NULL,
        sync_state TEXT NOT NULL,
        PRIMARY KEY (user_id, profile_id)
      )
    ''');
  }

  Future<String> _databasePassword() async {
    final storedPassword = await _secureStorage.read(key: _databaseKeyName);
    if (storedPassword != null && storedPassword.isNotEmpty) {
      return storedPassword;
    }

    final random = Random.secure();
    final password = base64UrlEncode(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    await _secureStorage.write(key: _databaseKeyName, value: password);
    return password;
  }

  Future<void> save({
    required String userId,
    required String recordId,
    required Map<String, dynamic> data,
    required String syncState,
  }) async {
    final db = await _db;
    await db.insert('analysis_history', {
      'user_id': userId,
      'record_id': recordId,
      'data_json': jsonEncode(data),
      'sync_state': syncState,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> saveChildProfile({
    required String userId,
    required String profileId,
    required Map<String, dynamic> data,
    required String syncState,
  }) async {
    final db = await _db;
    await db.insert('child_profiles', {
      'user_id': userId,
      'profile_id': profileId,
      'data_json': jsonEncode(data),
      'sync_state': syncState,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<OfflineChildProfileRecord>> getUserChildProfiles(
    String userId,
  ) async {
    final db = await _db;
    final rows = await db.query(
      'child_profiles',
      where: 'user_id = ?',
      whereArgs: [userId],
    );

    return rows
        .map(
          (row) => OfflineChildProfileRecord(
            id: row['profile_id']! as String,
            data:
                jsonDecode(row['data_json']! as String) as Map<String, dynamic>,
            syncState: row['sync_state']! as String,
          ),
        )
        .toList();
  }

  Future<List<OfflineChildProfileRecord>> getPendingChildProfiles(
    String userId,
  ) async {
    final db = await _db;
    final rows = await db.query(
      'child_profiles',
      where: 'user_id = ? AND sync_state != ?',
      whereArgs: [userId, 'synced'],
    );

    return rows
        .map(
          (row) => OfflineChildProfileRecord(
            id: row['profile_id']! as String,
            data:
                jsonDecode(row['data_json']! as String) as Map<String, dynamic>,
            syncState: row['sync_state']! as String,
          ),
        )
        .toList();
  }

  Future<void> markChildProfileSynced(String userId, String profileId) async {
    final db = await _db;
    await db.update(
      'child_profiles',
      {'sync_state': 'synced'},
      where: 'user_id = ? AND profile_id = ?',
      whereArgs: [userId, profileId],
    );
  }

  Future<List<OfflineAnalysisRecord>> getUserRecords(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'analysis_history',
      where: 'user_id = ? AND sync_state != ?',
      whereArgs: [userId, 'pending_delete'],
    );

    return rows
        .map(
          (row) => OfflineAnalysisRecord(
            id: row['record_id']! as String,
            data:
                jsonDecode(row['data_json']! as String) as Map<String, dynamic>,
            syncState: row['sync_state']! as String,
          ),
        )
        .toList();
  }

  Future<List<OfflineAnalysisRecord>> getPendingRecords(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'analysis_history',
      where: 'user_id = ? AND sync_state != ?',
      whereArgs: [userId, 'synced'],
    );

    return rows
        .map(
          (row) => OfflineAnalysisRecord(
            id: row['record_id']! as String,
            data:
                jsonDecode(row['data_json']! as String) as Map<String, dynamic>,
            syncState: row['sync_state']! as String,
          ),
        )
        .toList();
  }

  Future<void> markSynced(String userId, String recordId) async {
    final db = await _db;
    await db.update(
      'analysis_history',
      {'sync_state': 'synced'},
      where: 'user_id = ? AND record_id = ?',
      whereArgs: [userId, recordId],
    );
  }

  Future<void> markDeletePending(String userId, String recordId) async {
    final db = await _db;
    await db.insert('analysis_history', {
      'user_id': userId,
      'record_id': recordId,
      'data_json': '{}',
      'sync_state': 'pending_delete',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> remove(String userId, String recordId) async {
    final db = await _db;
    await db.delete(
      'analysis_history',
      where: 'user_id = ? AND record_id = ?',
      whereArgs: [userId, recordId],
    );
  }
}
