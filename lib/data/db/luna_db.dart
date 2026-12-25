/// Two tables, `meta` (by key) and `records` (by id), behind one interface.
///
/// Web: IndexedDB, the very database the Next.js app made (see web_db.dart).
/// Android and iOS: SQLite with the same two tables and the same JSON (native_db.dart).
library;

import 'native_db.dart' if (dart.library.js_interop) 'web_db.dart' as platform;

/// Internal ids keep the app's first name, "thinkal" (database, encryption labels, storage
/// keys, channel, cache names): renaming them would leave existing data unreadable.
const dbName = 'thinkal';

/// The encryption label of a record. Never change.
String recordAad(String id) => 'thinkal:1:$id';

/// What `records` holds: only the random id is outside the payload.
/// The payload is `{p: {kind, value}}`, or `{iv, ct}` when a PIN is on.
class StoredRecord {
  const StoredRecord(this.id, this.payload);
  final String id;
  final Map<String, Object?> payload;
}

class DbSnapshot {
  const DbSnapshot(this.meta, this.records);
  final Map<String, Object?> meta;
  final List<StoredRecord> records;
}

/// One all-or-nothing write. Steps run in the order of these fields.
class DbBatch {
  const DbBatch({
    this.mustBeAbsent,
    this.checkKey,
    this.check,
    this.clearRecords = false,
    this.putRecords = const [],
    this.deleteRecords = const [],
    this.clearMeta = false,
    this.putMeta = const {},
    this.deleteMeta = const [],
    this.mergePrefs,
  });

  /// The write fails if `meta` has this key. Needs no read first, so nothing waits.
  final String? mustBeAbsent;

  /// The write fails unless [check] accepts the value now under [checkKey].
  final String? checkKey;
  final bool Function(Object? value)? check;

  final bool clearRecords;
  final List<StoredRecord> putRecords;
  final List<String> deleteRecords;
  final bool clearMeta;
  final Map<String, Object?> putMeta;
  final List<String> deleteMeta;

  /// Given the stored prefs, the prefs to store: another tab's changes are not overwritten.
  final Map<String, Object?> Function(Map<String, Object?>? stored)? mergePrefs;
}

abstract interface class LunaDb {
  factory LunaDb([String name = dbName]) => platform.createDb(name);

  Future<void> open();
  Future<Object?> meta(String key);
  Future<DbSnapshot> read();

  /// When the database is open and [batch] is ready, every request is sent before this
  /// returns, so a page closed in the same moment loses nothing.
  Future<void> write(DbBatch batch);

  /// Called when another tab has changed the data. Never fires on Android and iOS.
  set onExternalChange(void Function()? listener);
  void announce();

  /// Small notes that are not her data: `thinkal.ui`, `thinkal.hideSeen`.
  String? flag(String key);
  void setFlag(String key, String? value);

  /// Asks the browser not to clear this site's data by itself.
  void persist();
  void close();
}
