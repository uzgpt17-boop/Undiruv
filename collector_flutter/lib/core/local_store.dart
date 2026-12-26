import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';

class LocalStore {
  LocalStore._();
  static final LocalStore instance = LocalStore._();
  static const _keyName = 'undiruv_offline_aes_key_v1';
  static const _dbName = 'undiruv_collector_secure.db';
  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  final AesGcm _aes = AesGcm.with256bits();
  final Uuid _uuid = const Uuid();
  Database? _database;
  SecretKey? _dataKey;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final root = await getDatabasesPath();
    final db = await openDatabase(
      p.join(root, _dbName),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE cache_records (
            id TEXT PRIMARY KEY,
            owner_id TEXT NOT NULL,
            record_type TEXT NOT NULL,
            encrypted_payload TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_cache_owner_type ON cache_records(owner_id, record_type)');
        await db.execute('''
          CREATE TABLE sync_queue (
            id TEXT PRIMARY KEY,
            owner_id TEXT NOT NULL,
            operation_type TEXT NOT NULL,
            encrypted_payload TEXT NOT NULL,
            status TEXT NOT NULL,
            attempts INTEGER NOT NULL DEFAULT 0,
            last_error TEXT,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_sync_owner_status ON sync_queue(owner_id, status, created_at)');
      },
    );
    _database = db;
    return db;
  }

  Future<SecretKey> _getKey() async {
    if (_dataKey != null) return _dataKey!;
    final saved = await _secure.read(key: _keyName);
    if (saved != null) {
      _dataKey = SecretKey(base64Url.decode(saved));
      return _dataKey!;
    }
    final key = await _aes.newSecretKey();
    final bytes = await key.extractBytes();
    await _secure.write(key: _keyName, value: base64UrlEncode(bytes));
    _dataKey = key;
    return key;
  }

  Future<String> _encrypt(JsonMap value) async {
    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(value)),
      secretKey: await _getKey(),
      nonce: _aes.newNonce(),
    );
    return base64UrlEncode(<int>[...box.nonce, ...box.cipherText, ...box.mac.bytes]);
  }

  Future<JsonMap> _decrypt(String encoded) async {
    final bytes = base64Url.decode(encoded);
    if (bytes.length < 28) throw const FormatException('Offline ma’lumot buzilgan');
    final nonce = bytes.sublist(0, 12);
    final macBytes = bytes.sublist(bytes.length - 16);
    final cipherText = bytes.sublist(12, bytes.length - 16);
    final clear = await _aes.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
      secretKey: await _getKey(),
    );
    final decoded = jsonDecode(utf8.decode(clear));
    if (decoded is! Map) throw const FormatException('Offline ma’lumot formati noto‘g‘ri');
    return Map<String, dynamic>.from(decoded);
  }

  Future<void> replaceRecords(String ownerId, String type, List<JsonMap> records) async {
    final db = await database;
    final batch = db.batch();
    batch.delete('cache_records', where: 'owner_id = ? AND record_type = ?', whereArgs: [ownerId, type]);
    for (final record in records) {
      batch.insert('cache_records', {
        'id': _uuid.v4(),
        'owner_id': ownerId,
        'record_type': type,
        'encrypted_payload': await _encrypt(record),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }
    await batch.commit(noResult: true);
  }

  Future<List<JsonMap>> readRecords(String ownerId, String type) async {
    final db = await database;
    final rows = await db.query(
      'cache_records',
      columns: ['encrypted_payload'],
      where: 'owner_id = ? AND record_type = ?',
      whereArgs: [ownerId, type],
    );
    final result = <JsonMap>[];
    for (final row in rows) {
      try {
        result.add(await _decrypt(row['encrypted_payload'] as String));
      } catch (_) {}
    }
    return result;
  }

  Future<void> saveProfile(String ownerId, JsonMap profile, DateTime verifiedAt) async {
    await replaceRecords(ownerId, 'profile', [
      {...profile, '_verified_at': verifiedAt.toUtc().toIso8601String()},
    ]);
  }

  Future<JsonMap?> readProfile(String ownerId) async {
    final rows = await readRecords(ownerId, 'profile');
    return rows.isEmpty ? null : rows.first;
  }

  Future<String> enqueue(String ownerId, String type, JsonMap payload) async {
    final db = await database;
    final id = _uuid.v4();
    await db.insert('sync_queue', {
      'id': id,
      'owner_id': ownerId,
      'operation_type': type,
      'encrypted_payload': await _encrypt(payload),
      'status': 'pending',
      'attempts': 0,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    return id;
  }

  Future<List<OfflineOperation>> queued(String ownerId) async {
    final db = await database;
    final rows = await db.query(
      'sync_queue',
      where: 'owner_id = ? AND status IN (?, ?)',
      whereArgs: [ownerId, 'pending', 'failed'],
      orderBy: 'created_at ASC',
    );
    final result = <OfflineOperation>[];
    for (final row in rows) {
      try {
        result.add(OfflineOperation(
          id: row['id'] as String,
          type: row['operation_type'] as String,
          payload: await _decrypt(row['encrypted_payload'] as String),
          status: row['status'] as String,
          attempts: row['attempts'] as int,
          createdAt: DateTime.parse(row['created_at'] as String),
          lastError: row['last_error'] as String?,
        ));
      } catch (_) {}
    }
    return result;
  }

  Future<void> updateOperation(String id, {required String status, int? attempts, String? error}) async {
    final db = await database;
    await db.update(
      'sync_queue',
      {'status': status, if (attempts != null) 'attempts': attempts, 'last_error': error},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> pendingCount(String ownerId) async {
    final db = await database;
    final rows = await db.rawQuery(
      "SELECT COUNT(*) AS count FROM sync_queue WHERE owner_id = ? AND status IN ('pending','failed')",
      [ownerId],
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<void> removeOperation(String id) async {
    final db = await database;
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearOwner(String ownerId) async {
    final db = await database;
    await db.delete('cache_records', where: 'owner_id = ?', whereArgs: [ownerId]);
    await db.delete('sync_queue', where: 'owner_id = ?', whereArgs: [ownerId]);
  }

  Future<void> clearAll() async {
    final db = await database;
    await db.delete('cache_records');
    await db.delete('sync_queue');
    await _secure.delete(key: _keyName);
    _dataKey = null;
  }
}
