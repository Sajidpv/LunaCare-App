/// Stands in for the phone's database: SQLite in memory, through the real [NativeDb].
library;

import 'dart:io';

import 'package:lunacare/data/db/luna_db.dart';
import 'package:lunacare/data/db/native_db.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A database file of its own. Open the same [path] twice to act as a restarted app.
NativeDb fileDb(String path) => NativeDb(path, factory: databaseFactoryFfiNoIsolate);

String tempDbPath() => '${Directory.systemTemp.createTempSync('luna').path}/thinkal.db';

/// Fails the next write, as a full phone would.
class FailingDb implements LunaDb {
  FailingDb(this.inner);
  final LunaDb inner;
  bool failNext = false;

  @override
  Future<void> write(DbBatch batch) {
    if (failNext) {
      failNext = false;
      return Future.error(StateError('QuotaExceededError'));
    }
    return inner.write(batch);
  }

  @override
  Future<void> open() => inner.open();
  @override
  Future<Object?> meta(String key) => inner.meta(key);
  @override
  Future<DbSnapshot> read() => inner.read();
  @override
  set onExternalChange(void Function()? listener) => inner.onExternalChange = listener;
  @override
  void announce() => inner.announce();
  @override
  String? flag(String key) => inner.flag(key);
  @override
  void setFlag(String key, String? value) => inner.setFlag(key, value);
  @override
  void persist() => inner.persist();
  @override
  void close() => inner.close();
}
