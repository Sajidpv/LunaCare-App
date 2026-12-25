/// SQLite for Android and iOS, in the app's own private folder: the same two tables as the
/// web database, with values as JSON text.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'luna_db.dart';

LunaDb createDb(String name) => NativeDb(name);

class NativeDb implements LunaDb {
  /// [factory] and an in-memory [name] are for tests.
  NativeDb(this.name, {this._factory});

  final String name;
  final DatabaseFactory? _factory;
  Database? _db;
  Future<Database>? _opening;
  final Map<String, String> _flags = {};

  static const _flagKey = 'flag:';

  /// A plain name is a file in the app's databases folder. On iOS it is in `store` there,
  /// which ios/Runner/AppDelegate.swift keeps out of backups and protects.
  @visibleForTesting
  static String pathFor(String name) {
    if (name.contains(':') || name.contains('/')) return name;
    return defaultTargetPlatform == TargetPlatform.iOS ? 'store/$name.db' : '$name.db';
  }

  Future<Database> _connect() async => _db ??= await (_opening ??= _open().whenComplete(() => _opening = null));

  Future<Database> _open() async {
    final db = await (_factory ?? databaseFactory).openDatabase(
      pathFor(name),
      options: OpenDatabaseOptions(
        version: 1,
        // Deleted and replaced rows are overwritten with zeros, so that turning the PIN on or
        // erasing leaves no readable copy in the file's free pages. The PRAGMA answers with a row.
        onConfigure: (db) => db.rawQuery('PRAGMA secure_delete = ON'),
        onCreate: (db, _) async {
          await db.execute('CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT)');
          await db.execute('CREATE TABLE records (id TEXT PRIMARY KEY, payload TEXT NOT NULL)');
        },
        singleInstance: _factory == null,
      ),
    );
    for (final row in await db.query('meta', where: 'key LIKE ?', whereArgs: ['$_flagKey%'])) {
      _flags[(row['key']! as String).substring(_flagKey.length)] = jsonDecode(row['value']! as String) as String;
    }
    return db;
  }

  @override
  Future<void> open() => _connect();

  static Future<Object?> _get(DatabaseExecutor db, String key) async {
    final rows = await db.query('meta', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : jsonDecode(rows.first['value']! as String);
  }

  static Future<void> _put(DatabaseExecutor db, String key, Object? value) =>
      db.insert('meta', {'key': key, 'value': jsonEncode(value)}, conflictAlgorithm: ConflictAlgorithm.replace);

  @override
  Future<Object?> meta(String key) async => _get(await _connect(), key);

  @override
  Future<DbSnapshot> read() async => (await _connect()).transaction((tx) async {
    final meta = await tx.query('meta');
    final records = await tx.query('records');
    return DbSnapshot(
      {for (final m in meta) m['key']! as String: jsonDecode(m['value']! as String)},
      [for (final r in records) StoredRecord(r['id']! as String, (jsonDecode(r['payload']! as String) as Map).cast<String, Object?>())],
    );
  });

  @override
  Future<void> write(DbBatch b) async => (await _connect()).transaction((tx) async {
    if (b.mustBeAbsent case final key?) {
      if ((await tx.query('meta', columns: ['key'], where: 'key = ?', whereArgs: [key])).isNotEmpty) throw StateError('$key exists');
    }
    if (b.checkKey case final key?) {
      if (!b.check!(await _get(tx, key))) throw StateError('$key changed');
    }
    if (b.clearRecords) await tx.delete('records');
    final batch = tx.batch();
    for (final r in b.putRecords) {
      batch.insert('records', {'id': r.id, 'payload': jsonEncode(r.payload)}, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    for (final id in b.deleteRecords) {
      batch.delete('records', where: 'id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
    if (b.clearMeta) await tx.delete('meta', where: 'key NOT LIKE ?', whereArgs: ['$_flagKey%']);
    for (final e in b.putMeta.entries) {
      await _put(tx, e.key, e.value);
    }
    for (final key in b.deleteMeta) {
      await tx.delete('meta', where: 'key = ?', whereArgs: [key]);
    }
    if (b.mergePrefs case final merge?) {
      await _put(tx, 'prefs', merge(((await _get(tx, 'prefs')) as Map?)?.cast<String, Object?>()));
    }
  });

  @override
  set onExternalChange(void Function()? listener) {}
  @override
  void announce() {}
  @override
  void persist() {}

  @override
  String? flag(String key) => _flags[key];

  @override
  void setFlag(String key, String? value) {
    if (value == null) {
      _flags.remove(key);
    } else {
      _flags[key] = value;
    }
    _connect().then((db) => value == null ? db.delete('meta', where: 'key = ?', whereArgs: ['$_flagKey$key']) : _put(db, '$_flagKey$key', value)).ignore();
  }

  @override
  void close() {
    _db?.close();
    _db = null;
  }
}
