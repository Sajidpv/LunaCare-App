/// In-memory store backed by [LunaDb]. Port of src/lib/store.ts.
///
/// Writes update memory first, then go through one serial queue. Encryption is always
/// finished before a transaction starts.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:webcrypto/webcrypto.dart';

import '../core/ids.dart';
import '../domain/models.dart';
import '../domain/ops.dart';
import 'crypto.dart';
import 'db/luna_db.dart';
import 'migrate.dart';

export '../domain/ops.dart';

enum StoreStatus { loading, locked, ready, error }

/// Why the database could not be used.
enum StoreError { unavailable, newer }

@immutable
class StoreState {
  const StoreState({
    this.status = StoreStatus.loading,
    this.prefs = const Prefs(),
    this.data = const AppData(),
    this.pinEnabled = false,
    this.saveError = false,
    this.error,
  });

  final StoreStatus status;
  final Prefs prefs;
  final AppData data;
  final bool pinEnabled;

  /// "Couldn't save. Your phone may be out of space."
  final bool saveError;
  final StoreError? error;

  // Compared by identity on purpose: comparing a whole [AppData] on every tap is wasted work.
  StoreState copyWith({StoreStatus? status, Prefs? prefs, AppData? data, bool? pinEnabled, bool? saveError, StoreError? Function()? error}) => StoreState(
    status: status ?? this.status,
    prefs: prefs ?? this.prefs,
    data: data ?? this.data,
    pinEnabled: pinEnabled ?? this.pinEnabled,
    saveError: saveError ?? this.saveError,
    error: error == null ? this.error : error(),
  );
}

/// Result of a PIN try.
sealed class UnlockResult {
  const UnlockResult();
}

class Unlocked extends UnlockResult {
  const Unlocked();
}

class Refused extends UnlockResult {
  const Refused({required this.wait, required this.retryAt});

  /// True when it was too early to try; false when the PIN was wrong.
  final bool wait;

  /// Epoch ms.
  final int retryAt;
}

/// The `security` row. Field names are stored; see [Security.toJson].
class Security {
  const Security({required this.keyId, required this.iterations, required this.pin, required this.recovery, this.fails = 0, this.nextTryAt = 0});

  factory Security.fromJson(Map<Object?, Object?> j) => Security(
    keyId: j['keyId']! as String,
    iterations: (j['iterations']! as num).toInt(),
    pin: Wrap.fromJson(j['pin']! as Map),
    recovery: Wrap.fromJson(j['recovery']! as Map),
    fails: (j['fails']! as num).toInt(),
    nextTryAt: (j['nextTryAt']! as num).toInt(),
  );

  /// Identifies the data key, so another tab never writes with the wrong one.
  final String keyId;
  final int iterations;
  final Wrap pin;
  final Wrap recovery;
  final int fails;
  final int nextTryAt;

  Security copyWith({Wrap? pin, int? fails, int? nextTryAt}) => Security(
    keyId: keyId,
    iterations: iterations,
    pin: pin ?? this.pin,
    recovery: recovery,
    fails: fails ?? this.fails,
    nextTryAt: nextTryAt ?? this.nextTryAt,
  );

  Map<String, Object?> toJson() => {
    'v': 1,
    'keyId': keyId,
    'iterations': iterations,
    'pin': pin.toJson(),
    'recovery': recovery.toJson(),
    'fails': fails,
    'nextTryAt': nextTryAt,
  };
}

/// Read by web/index.html before the first paint. Not sensitive.
const uiMirrorKey = 'thinkal.ui';

/// Set once the Hide button has been explained.
const hideSeenKey = 'thinkal.hideSeen';

class LunaStore {
  LunaStore({LunaDb? db, this.iterations = pbkdf2Iterations, int Function()? now})
    : db = db ?? LunaDb(),
      _now = now ?? (() => DateTime.now().millisecondsSinceEpoch) {
    this.db.onExternalChange = () => _enqueue(_load).ignore();
  }

  final LunaDb db;

  /// Lowered only by tests.
  final int iterations;
  final int Function() _now;

  final ValueNotifier<StoreState> _state = ValueNotifier(const StoreState());
  ValueListenable<StoreState> get listenable => _state;
  StoreState get state => _state.value;

  AesGcmSecretKey? _key;
  String? _keyId;
  Future<void> _queue = Future.value();

  /// Queued jobs that a write must not overtake (load, PIN changes, restore, erase).
  int _exclusive = 0;

  /// Resolves when the last write has opened its transaction, which fixes its order.
  Future<void> _begun = Future.value();
  final Set<List<Op>> _pending = {};
  final Set<Map<String, Object?>> _pendingPrefs = {};
  bool _persisted = false;

  /// Rows on disk that this version cannot read. They are left alone, never deleted.
  int unreadable = 0;

  void _set(StoreState next) => _state.value = next;

  static Future<void> _quiet(Future<Object?> f) => f.then((_) {}, onError: (Object _) {});

  Future<T> _enqueue<T>(Future<T> Function() job) {
    _exclusive++;
    final run = _queue.then((_) => job()).whenComplete(() => _exclusive--);
    _queue = _quiet(run);
    return run;
  }

  /// A reload or a closed app aborts any transaction that still needs this page. So a write
  /// does not wait for earlier writes to finish: once its rows are ready it sends every
  /// request at once. Transactions run in the order they were opened.
  Future<void> _write(FutureOr<DbBatch> Function() prepare) {
    Future<void> start() {
      final prepared = Future.sync(prepare);
      _quiet(prepared);
      final finished = Completer<void>();
      final opened = _begun.then((_) async {
        final batch = await prepared;
        unawaited(db.write(batch).then(finished.complete, onError: finished.completeError));
      });
      opened.then((_) {}, onError: finished.completeError);
      _begun = _quiet(opened);
      return finished.future;
    }

    if (_exclusive > 0) return _enqueue(start);
    final finished = start();
    final settled = _quiet(finished);
    _queue = _queue.then((_) => settled);
    return finished;
  }

  void _mirror(Prefs p) => db.setFlag(uiMirrorKey, jsonEncode({'theme': p.theme.name, 'lang': p.lang.name, 'discreet': p.discreet}));

  static Map<String, Object?> _entity(Put p) => {'kind': p.kind.name, 'value': p.value.toJson()};

  Future<List<StoredRecord>> _seal(Map<String, Map<String, Object?>> entities, AesGcmSecretKey? key) => Future.wait([
    for (final MapEntry(key: id, value: entity) in entities.entries)
      key == null
          ? Future.value(StoredRecord(id, {'p': entity}))
          : encryptText(key, jsonEncode(entity), recordAad(id)).then((s) => StoredRecord(id, s.toJson())),
  ]);

  /// Decrypts rows without reading what they mean, so nothing unknown is ever dropped.
  Future<Map<String, Map<String, Object?>>> _unseal(List<StoredRecord> records, AesGcmSecretKey? key) async {
    final entities = await Future.wait([
      for (final StoredRecord(:id, :payload) in records)
        if (payload['p'] case final Map<Object?, Object?> p)
          Future.value(p.cast<String, Object?>())
        else if (key == null)
          Future<Map<String, Object?>>.error(StateError('Locked'))
        else
          decryptText(
            key,
            Sealed(iv: payload['iv']! as String, ct: payload['ct']! as String),
            recordAad(id),
          ).then((text) => (jsonDecode(text) as Map).cast<String, Object?>()),
    ]);
    return {for (final (i, r) in records.indexed) r.id: entities[i]};
  }

  AppData _parse(Iterable<Map<String, Object?>> entities) {
    final rows = {for (final k in Kind.values) k: <Entry>[]};
    unreadable = 0;
    for (final e in entities) {
      try {
        final kind = Kind.values.byName(e['kind']! as String);
        final value = (e['value']! as Map).cast<String, Object?>();
        rows[kind]!.add(kind.fromJson(kind == Kind.profiles ? upgradeProfile(value) : value));
      } on Object {
        unreadable++;
      }
    }
    return AppData.fromLists((k) => rows[k]!);
  }

  /// Reads everything from disk. Must run inside the queue.
  Future<void> _load() async {
    final DbSnapshot(:meta, :records) = await db.read();
    var prefsJson = {...const Prefs().toJson(), ...?(meta['prefs'] as Map?)?.cast<String, Object?>()};
    for (final patch in _pendingPrefs) {
      prefsJson = {...prefsJson, ...patch};
    }
    final prefs = Prefs.fromJson(prefsJson);
    final version = (meta['schemaVersion'] as num?)?.toInt();
    if (version != null && version > schemaVersion) {
      _set(state.copyWith(status: StoreStatus.error, error: () => StoreError.newer));
      return;
    }
    final security = meta['security'] == null ? null : Security.fromJson(meta['security']! as Map);
    if (security != null && (_key == null || _keyId != security.keyId)) {
      _key = null;
      _keyId = null;
      _set(state.copyWith(status: StoreStatus.locked, prefs: prefs, data: const AppData(), pinEnabled: true));
      return;
    }
    if (security == null) {
      _key = null;
      _keyId = null;
    }
    var data = _parse((await _unseal(records, _key)).values);
    if (version != null && version < schemaVersion) {
      data = migrate(data, version);
      await db.write(
        DbBatch(
          clearRecords: true,
          putRecords: await _seal({for (final p in putAll(data)) p.id: _entity(p)}, _key),
          putMeta: {'schemaVersion': schemaVersion, 'rev': newId()},
        ),
      );
    }
    for (final ops in _pending) {
      data = applyOps(data, ops);
    }
    _mirror(prefs);
    _set(state.copyWith(status: StoreStatus.ready, prefs: prefs, data: data, pinEnabled: security != null, error: () => null));
  }

  Future<void> open() => _enqueue(() async {
    try {
      await db.open();
      await _load();
    } on Object catch (e, s) {
      if (kDebugMode) debugPrint('open: $e\n$s');
      _set(state.copyWith(status: StoreStatus.error, error: () => StoreError.unavailable));
    }
  });

  void _fail() {
    _set(state.copyWith(saveError: true));
    // Roll memory back to what is really on disk (plus writes still waiting).
    _enqueue(_load).ignore();
  }

  /// The row whose presence means the key these rows were sealed with is no longer in use:
  /// without a PIN that is `security` itself, with one the mark left when a key is retired.
  static String _guard(String? usedKeyId) => usedKeyId == null ? 'security' : 'retired:$usedKeyId';

  /// Applies a batch of changes atomically. Resolves to false if it could not be saved.
  Future<bool> commit(List<Op> ops) {
    if (state.status != StoreStatus.ready) return Future.value(false);
    _pending.add(ops);
    _set(state.copyWith(data: applyOps(state.data, ops), saveError: false));
    final puts = {for (final o in ops.whereType<Put>()) o.id: _entity(o)};
    final removes = [for (final o in ops.whereType<Remove>()) o.id];
    DbBatch batch(String? usedKeyId, List<StoredRecord> rows) => DbBatch(
      mustBeAbsent: _guard(usedKeyId),
      putRecords: rows,
      deleteRecords: removes,
      // `rev` changes on every write. Not a counter, so that writing it needs no read first.
      putMeta: {'schemaVersion': schemaVersion, 'rev': newId()},
    );
    return _write(() {
      final usedKeyId = _keyId;
      final key = _key;
      // Without a PIN there is nothing to wait for.
      if (key == null) {
        return batch(usedKeyId, [
          for (final e in puts.entries) StoredRecord(e.key, {'p': e.value}),
        ]);
      }
      return _seal(puts, key).then((rows) => batch(usedKeyId, rows));
    }).then(
      (_) {
        _pending.remove(ops);
        db.announce();
        if (!_persisted && ops.any((o) => o is Put && o.kind == Kind.periods)) {
          _persisted = true;
          db.persist();
        }
        return true;
      },
      onError: (Object e) {
        if (kDebugMode) debugPrint('commit: $e');
        _pending.remove(ops);
        _fail();
        return false;
      },
    );
  }

  /// `store.setPrefs((p) => p.copyWith(lang: Lang.ml))`. Only the fields that change are
  /// merged onto what is on disk, so another tab's changes are not overwritten.
  Future<bool> setPrefs(Prefs Function(Prefs prefs) change) {
    final before = state.prefs.toJson();
    final prefs = change(state.prefs);
    final after = prefs.toJson();
    final own = {
      for (final k in {...before.keys, ...after.keys})
        if (before[k] != after[k]) k: after[k],
    };
    _pendingPrefs.add(own);
    _set(state.copyWith(prefs: prefs, saveError: false));
    _mirror(prefs);
    return _write(
      () => DbBatch(putMeta: {'rev': newId()}, mergePrefs: (stored) => {...const Prefs().toJson(), ...?stored, ...own}..removeWhere((_, v) => v == null)),
    ).then(
      (_) {
        _pendingPrefs.remove(own);
        db.announce();
        return true;
      },
      onError: (Object _) {
        _pendingPrefs.remove(own);
        _fail();
        return false;
      },
    );
  }

  /// Swaps records and `security` in one transaction; a failure leaves the old state.
  Future<void> _reencrypt(AesGcmSecretKey? nextKey, Security? security) async {
    final DbSnapshot(:meta, :records) = await db.read();
    final sealed = await _seal(await _unseal(records, _key), nextKey);
    final old = _keyId;
    await db.write(
      DbBatch(
        checkKey: 'rev',
        check: (rev) => rev == meta['rev'],
        clearRecords: true,
        putRecords: sealed,
        putMeta: {
          if (security != null) 'security': security.toJson(),
          // A tab still holding the old key must not write with it again.
          if (old != null && old != security?.keyId) 'retired:$old': true,
          'rev': newId(),
        },
        deleteMeta: [if (security == null) 'security'],
      ),
    );
    _key = nextKey;
    _keyId = security?.keyId;
    _set(state.copyWith(pinEnabled: security != null));
    db.announce();
  }

  Future<(Security, String)> _buildSecurity(Uint8List dek, String pin, String id, [String? code]) async {
    final recoveryCode = code ?? generateRecoveryCode();
    final security = Security(
      keyId: id,
      iterations: iterations,
      pin: await wrapDek(dek, pin, iterations),
      recovery: await wrapDek(dek, recoveryCode, iterations),
    );
    return (security, recoveryCode);
  }

  static void _checkPin(String pin) {
    if (!isValidPin(pin)) throw ArgumentError('PIN must be 6 digits');
  }

  /// Turns the PIN on and returns the recovery code, which is shown once. The screen passes
  /// a code it has already shown and had confirmed, so the PIN is never on without it.
  Future<String> enablePin(String pin, [String? code]) => _enqueue(() async {
    if (state.status != StoreStatus.ready || state.pinEnabled) throw StateError('Not allowed');
    _checkPin(pin);
    final dek = generateDek();
    try {
      final (security, recoveryCode) = await _buildSecurity(dek, pin, newId(), code);
      await _reencrypt(await importDek(dek), security);
      return recoveryCode;
    } finally {
      dek.fillRange(0, dek.length, 0);
    }
  });

  Future<Security?> _security() async {
    final row = await db.meta('security');
    return row == null ? null : Security.fromJson(row as Map);
  }

  Future<void> _putSecurity(Security s) => db.write(DbBatch(putMeta: {'security': s.toJson()}));

  /// Checks the PIN and, if right, hands the raw data key to [apply], then zeroes it.
  Future<UnlockResult> _withPin(String pin, Future<void> Function(Uint8List dek, Security security) apply) async {
    final security = await _security();
    if (security == null) throw StateError('PIN is off');
    if (_now() < security.nextTryAt) return Refused(wait: true, retryAt: security.nextTryAt);
    final dek = await unwrapDek(security.pin, pin, security.iterations);
    if (dek == null) {
      final fails = security.fails + 1;
      final nextTryAt = _now() + retryDelayMs(fails);
      await _putSecurity(security.copyWith(fails: fails, nextTryAt: nextTryAt));
      return Refused(wait: false, retryAt: nextTryAt);
    }
    try {
      final clean = security.copyWith(fails: 0, nextTryAt: 0);
      await _putSecurity(clean);
      await apply(dek, clean);
    } finally {
      dek.fillRange(0, dek.length, 0);
    }
    return const Unlocked();
  }

  Future<UnlockResult> unlock(String pin) => _enqueue(
    () => _withPin(pin, (dek, security) async {
      _key = await importDek(dek);
      _keyId = security.keyId;
      await _load();
    }),
  );

  Future<UnlockResult> disablePin(String pin) => _enqueue(
    () => _withPin(pin, (dek, _) async {
      _key = await importDek(dek);
      await _reencrypt(null, null);
    }),
  );

  /// Rewraps the data key only; records are untouched.
  Future<UnlockResult> changePin(String current, String next) => _enqueue(() async {
    _checkPin(next);
    return _withPin(current, (dek, security) async => _putSecurity(security.copyWith(pin: await wrapDek(dek, next, security.iterations))));
  });

  /// Forgotten PIN: the recovery code sets a new PIN and is replaced by a new code, which is
  /// returned. Null when [code] is wrong.
  Future<String?> recover(String code, String newPin, [String? nextCode]) => _enqueue(() async {
    _checkPin(newPin);
    final security = await _security();
    if (security == null) return null;
    final dek = await unwrapDek(security.recovery, normalizeRecoveryCode(code), security.iterations);
    if (dek == null) return null;
    try {
      final (next, recoveryCode) = await _buildSecurity(dek, newPin, security.keyId, nextCode);
      await _putSecurity(next);
      _key = await importDek(dek);
      _keyId = security.keyId;
      await _load();
      return recoveryCode;
    } finally {
      dek.fillRange(0, dek.length, 0);
    }
  });

  Future<void> lock() => _enqueue(() async {
    if (!state.pinEnabled) return;
    _key = null;
    _keyId = null;
    _set(state.copyWith(status: StoreStatus.locked, data: const AppData()));
  });

  /// Restore: swaps in the whole data set and prefs atomically, keeping the PIN as it is.
  Future<bool> replaceAll(AppData data, Prefs prefs) => _enqueue(() async {
    if (state.status != StoreStatus.ready) return false;
    try {
      final usedKeyId = _keyId;
      final sealed = await _seal({for (final p in putAll(data)) p.id: _entity(p)}, _key);
      await db.write(
        DbBatch(
          checkKey: 'security',
          check: (v) => (v == null ? null : (v as Map)['keyId']) == usedKeyId,
          clearRecords: true,
          putRecords: sealed,
          putMeta: {'prefs': prefs.toJson(), 'schemaVersion': schemaVersion, 'rev': newId()},
        ),
      );
      db.announce();
      await _load();
      return true;
    } on Object {
      _fail();
      return false;
    }
  });

  /// Delete all data, including the PIN. Also the "erase and start again" path.
  Future<void> eraseAll() => _enqueue(() async {
    final old = _keyId ?? (await _security())?.keyId;
    await db.write(DbBatch(clearRecords: true, clearMeta: true, putMeta: {if (old != null) 'retired:$old': true}));
    _key = null;
    _keyId = null;
    _pending.clear();
    _pendingPrefs.clear();
    db
      ..setFlag(uiMirrorKey, null)
      ..setFlag(hideSeenKey, null);
    _set(const StoreState(status: StoreStatus.ready));
    db.announce();
  });

  /// Resolves when every queued write has finished.
  Future<void> flush() => _enqueue(() async {});

  void close() {
    db
      ..onExternalChange = null
      ..close();
  }
}
