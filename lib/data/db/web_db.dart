/// IndexedDB "thinkal", version 10, exactly as src/lib/db.ts made it.
///
/// Rows are plain structured-clone objects, not JSON text: `meta` rows are `{key, value}` and
/// `records` rows `{id, payload}`. jsify/dartify keep that shape, so this build and the
/// Next.js build can open each other's database.
library;

import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'luna_db.dart';

LunaDb createDb(String name) => WebDb(name);

// The number Dexie gave its version 1, so a database made with it still opens.
const _version = 10;

Map<String, Object?> _map(JSAny? v) => (v.dartify()! as Map).cast<String, Object?>();

class WebDb implements LunaDb {
  WebDb(this.name) {
    _channel.onmessage = ((web.Event _) => _onExternalChange?.call()).toJS;
  }

  final String name;
  late final web.BroadcastChannel _channel = web.BroadcastChannel(name);
  void Function()? _onExternalChange;
  web.IDBDatabase? _db;
  Future<web.IDBDatabase>? _opening;

  @override
  set onExternalChange(void Function()? listener) => _onExternalChange = listener;

  @override
  void announce() => _channel.postMessage('changed'.toJS);

  Future<web.IDBDatabase> _connect() {
    if (_db case final db?) return Future.value(db);
    return _opening ??= _open().whenComplete(() => _opening = null);
  }

  Future<web.IDBDatabase> _open() {
    final done = Completer<web.IDBDatabase>();
    final web.IDBOpenDBRequest request;
    try {
      request = web.window.indexedDB.open(name, _version);
    } on Object catch (e) {
      return Future.error(e);
    }
    request.onupgradeneeded = ((web.Event _) {
      final db = request.result! as web.IDBDatabase;
      db.createObjectStore('meta', web.IDBObjectStoreParameters(keyPath: 'key'.toJS));
      db.createObjectStore('records', web.IDBObjectStoreParameters(keyPath: 'id'.toJS));
    }).toJS;
    request.onsuccess = ((web.Event _) {
      final db = request.result! as web.IDBDatabase;
      db.onversionchange = ((web.Event _) {
        db.close();
        _db = null;
      }).toJS;
      _db = db;
      done.complete(db);
    }).toJS;
    request.onerror = ((web.Event _) => done.completeError(StateError('IndexedDB: ${request.error?.name}'))).toJS;
    return done.future;
  }

  @override
  Future<void> open() => _connect();

  Future<void> _finished(web.IDBTransaction tx) {
    final done = Completer<void>();
    tx.oncomplete = ((web.Event _) => done.complete()).toJS;
    tx.onabort = ((web.Event _) => done.completeError(StateError('Transaction aborted: ${tx.error?.name}'))).toJS;
    return done.future;
  }

  static JSArray<JSString> _stores(List<String> names) => names.map((n) => n.toJS).toList().toJS;

  @override
  Future<Object?> meta(String key) async {
    final tx = (await _connect()).transaction(_stores(const ['meta']), 'readonly');
    final request = tx.objectStore('meta').get(key.toJS);
    await _finished(tx);
    return request.result == null ? null : _map(request.result)['value'];
  }

  @override
  Future<DbSnapshot> read() async {
    final tx = (await _connect()).transaction(_stores(const ['meta', 'records']), 'readonly');
    final meta = tx.objectStore('meta').getAll();
    final records = tx.objectStore('records').getAll();
    await _finished(tx);
    List<Map<String, Object?>> rows(web.IDBRequest r) => [for (final x in (r.result! as JSArray<JSAny?>).toDart) _map(x)];
    return DbSnapshot(
      {for (final m in rows(meta)) m['key']! as String: m['value']},
      [for (final r in rows(records)) StoredRecord(r['id']! as String, (r['payload']! as Map).cast<String, Object?>())],
    );
  }

  @override
  Future<void> write(DbBatch batch) {
    // Without the detour through a future when already open: see [LunaDb.write].
    final db = _db;
    return db == null ? _connect().then((db) => _send(db, batch)) : _send(db, batch);
  }

  Future<void> _send(web.IDBDatabase db, DbBatch b) {
    final web.IDBTransaction tx;
    try {
      tx = db.transaction(_stores(const ['meta', 'records']), 'readwrite');
    } on Object catch (e) {
      return Future.error(e);
    }
    final finished = _finished(tx);
    try {
      final meta = tx.objectStore('meta');
      if (b.mustBeAbsent case final key?) {
        // `add` fails, and so aborts everything, when the row exists.
        meta.add({'key': key, 'value': null}.jsify());
        meta.delete(key.toJS);
      }
      if (b.checkKey case final key?) {
        final request = meta.get(key.toJS);
        request.onsuccess = ((web.Event _) {
          if (b.check!(request.result == null ? null : _map(request.result)['value'])) {
            _steps(tx, b);
          } else {
            tx.abort();
          }
        }).toJS;
      } else {
        _steps(tx, b);
      }
    } on Object catch (e) {
      try {
        tx.abort();
      } on Object {
        // Already finished or aborted.
      }
      return finished.then((_) => throw e, onError: (Object _) => throw e);
    }
    return finished;
  }

  void _steps(web.IDBTransaction tx, DbBatch b) {
    final meta = tx.objectStore('meta');
    final records = tx.objectStore('records');
    if (b.clearRecords) records.clear();
    for (final r in b.putRecords) {
      records.put({'id': r.id, 'payload': r.payload}.jsify());
    }
    for (final id in b.deleteRecords) {
      records.delete(id.toJS);
    }
    if (b.clearMeta) meta.clear();
    b.putMeta.forEach((key, value) => meta.put({'key': key, 'value': value}.jsify()));
    for (final key in b.deleteMeta) {
      meta.delete(key.toJS);
    }
    if (b.mergePrefs case final merge?) {
      final request = meta.get('prefs'.toJS);
      request.onsuccess = ((web.Event _) {
        final stored = request.result == null ? null : (_map(request.result)['value'] as Map?)?.cast<String, Object?>();
        meta.put({'key': 'prefs', 'value': merge(stored)}.jsify());
        tx.commit();
      }).toJS;
    } else {
      // The browser finishes the transaction even if this page is closed now.
      tx.commit();
    }
  }

  // Storage can be blocked; the only effect is a theme flash or a missed explanation.
  @override
  String? flag(String key) {
    try {
      return web.window.localStorage.getItem(key);
    } on Object {
      return null;
    }
  }

  @override
  void setFlag(String key, String? value) {
    try {
      if (value == null) {
        web.window.localStorage.removeItem(key);
      } else {
        web.window.localStorage.setItem(key, value);
      }
    } on Object {
      return;
    }
  }

  @override
  void persist() {
    try {
      web.window.navigator.storage.persist().toDart.then((_) {}, onError: (Object _) {});
    } on Object {
      return;
    }
  }

  @override
  void close() {
    _channel.close();
    _db?.close();
    _db = null;
  }
}
