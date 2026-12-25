/// Backup files: making, reading and adding them. Port of src/lib/backup.ts.
///
/// Files made by the web app and by this one are the same, in both directions.
library;

import 'dart:convert';

import '../core/dates.dart';
import '../core/ids.dart';
import '../domain/limits.dart';
import '../domain/models.dart';
import 'crypto.dart';
import 'migrate.dart';
import 'validate.dart';

const backupFormat = 1;
const maxBackupBytes = 20 * 1024 * 1024;
const minPassphrase = 10;

// The app was first called Thinkal. The encryption label stays, or older backups could not be
// opened, and both names are accepted on import.
const _appNames = ['lunacare', 'thinkal'];
const _aad = 'thinkal:backup:1';

String backupFileName(ISODate today) => 'lunacare-$today.json';

/// Protected by [passphrase] when one is given. [iterations] is lowered only by tests.
Future<String> createBackup(AppData data, Prefs prefs, {String? passphrase, required String exportedAt, int iterations = pbkdf2Iterations}) async {
  final head = <String, Object?>{'app': 'lunacare', 'format': backupFormat, 'schema': schemaVersion, 'exportedAt': exportedAt};
  final body = {'prefs': prefs.toJson(), ...data.toJson()};
  if (passphrase == null) return jsonEncode({...head, 'encrypted': false, 'data': body});
  if (passphrase.length < minPassphrase) throw ArgumentError('Passphrase too short');
  final salt = randomBytes(16);
  final key = await deriveKey(passphrase, salt, iterations);
  final sealed = await encryptText(key, jsonEncode(body), _aad);
  return jsonEncode({
    ...head,
    'encrypted': true,
    'kdf': {'name': 'PBKDF2', 'hash': 'SHA-256', 'iterations': iterations, 'salt': base64.encode(salt)},
    'iv': sealed.iv,
    'data': sealed.ct,
  });
}

enum BackupError { tooLarge, notJson, notThinkal, newer, needPassphrase, wrongPassphrase, invalid }

sealed class ParsedBackup {
  const ParsedBackup();
}

class BackupRead extends ParsedBackup {
  const BackupRead({required this.data, required this.prefs, required this.exportedAt});
  final AppData data;
  final Prefs prefs;
  final String exportedAt;
}

class BackupRefused extends ParsedBackup {
  const BackupRefused(this.reason, [this.field]);
  final BackupError reason;

  /// The first bad field, for [BackupError.invalid].
  final String? field;
}

Result<Entry> _check(Kind kind, Object? row, ISODate today, String at) => switch (kind) {
  Kind.profiles => validateProfile(row, today, at),
  Kind.periods => validatePeriod(row, today, at),
  Kind.logs => validateDayLog(row, today, at),
  Kind.items => validateKitItem(row, today, at),
  Kind.purchases => validatePurchase(row, today, at),
  Kind.plans => validatePlan(row, today, at),
  Kind.checkins => validateCheckIn(row, today, at),
  Kind.routines => validateRoutineItem(row, today, at),
  Kind.ticks => validateRoutineTick(row, today, at),
  Kind.movements => validateMovement(row, today, at),
  Kind.tightenings => validateTightening(row, today, at),
  Kind.contacts => validateContact(row, today, at),
  Kind.visits => validateVisit(row, today, at),
  Kind.ashaLog => validateAshaEntry(row, today, at),
  Kind.asks => validateAsk(row, today, at),
};

// Added after the first builds: a file without them is still a whole backup.
const _later = {Kind.checkins, Kind.routines, Kind.ticks, Kind.movements, Kind.tightenings, Kind.contacts, Kind.visits, Kind.ashaLog, Kind.asks};

Future<ParsedBackup> parseBackup(String text, {required ISODate today, String? passphrase}) async {
  if (text.length > maxBackupBytes || utf8.encode(text).length > maxBackupBytes) return const BackupRefused(BackupError.tooLarge);
  final Object? file;
  try {
    file = jsonDecode(text);
  } on FormatException {
    return const BackupRefused(BackupError.notJson);
  }
  if (file is! Map || !_appNames.contains(file['app'])) return const BackupRefused(BackupError.notThinkal);
  final format = file['format'];
  final schema = file['schema'];
  if (format is! num || schema is! num || format < 1 || schema < 1) return const BackupRefused(BackupError.invalid, 'format');
  if (format > backupFormat || schema > schemaVersion) return const BackupRefused(BackupError.newer);

  var body = file['data'];
  if (file['encrypted'] == true) {
    if (passphrase == null || passphrase.isEmpty) return const BackupRefused(BackupError.needPassphrase);
    final kdf = file['kdf'];
    final iv = file['iv'];
    final sealed = file['data'];
    // The cap stops a crafted file from freezing the phone.
    if (kdf is! Map || iv is! String || sealed is! String) return const BackupRefused(BackupError.invalid, 'kdf');
    final salt = kdf['salt'];
    final iterations = kdf['iterations'];
    if (salt is! String || iterations is! num || iterations < 1 || iterations > 5000000 || iterations != iterations.truncate()) {
      return const BackupRefused(BackupError.invalid, 'kdf');
    }
    try {
      final key = await deriveKey(passphrase, base64.decode(salt), iterations.toInt());
      body = jsonDecode(await decryptText(key, Sealed(iv: iv, ct: sealed), _aad));
    } on Object {
      return const BackupRefused(BackupError.wrongPassphrase);
    }
  } else if (file['encrypted'] != false) {
    return const BackupRefused(BackupError.invalid, 'encrypted');
  }

  if (body is! Map) return const BackupRefused(BackupError.invalid, 'data');

  // A backup made east of here on the same day may be dated "tomorrow".
  final latest = addDays(today, 1);
  final rows = {for (final kind in Kind.values) kind: <Entry>[]};
  final ids = <String>{};
  final profileIds = <String>{};
  final logDays = <String>{};
  final weeks = <String>{};
  for (final kind in Kind.values) {
    final list = !body.containsKey(kind.name) && _later.contains(kind) ? const <Object?>[] : body[kind.name];
    if (list is! List) return BackupRefused(BackupError.invalid, kind.name);
    for (var i = 0; i < list.length; i++) {
      final at = '${kind.name}[$i]';
      final Entry row;
      switch (_check(kind, list[i], latest, at)) {
        case BadField(:final field):
          return BackupRefused(BackupError.invalid, field);
        case Valid(:final value):
          row = value;
      }
      if (!ids.add(row.id)) return BackupRefused(BackupError.invalid, '$at.id');
      // Profiles are read first, so every other row can be matched against them.
      if (row is Profile) {
        profileIds.add(row.id);
      } else if (!profileIds.contains(row.toJson()['profileId'])) {
        return BackupRefused(BackupError.invalid, '$at.profileId');
      }
      if (row is DayLog && !logDays.add('${row.profileId} ${row.date}')) return BackupRefused(BackupError.invalid, '$at.date');
      if (row is CheckIn && !weeks.add('${row.profileId} ${row.weekStart}')) return BackupRefused(BackupError.invalid, '$at.weekStart');
      rows[kind]!.add(row);
    }
  }
  if (profileIds.length > maxProfiles) return const BackupRefused(BackupError.invalid, 'profiles');

  // A link to a record that is not in the file is dropped, not an error.
  var data = AppData.fromLists((kind) => rows[kind]!);
  final plans = {for (final p in data.plans) p.id};
  final contacts = {for (final c in data.contacts) c.id};
  bool gone(String? id, Set<String> known) => id != null && !known.contains(id);
  data = data.copyWith(
    visits: [for (final v in data.visits) gone(v.planId, plans) ? v.copyWith(planId: () => null) : v],
    ashaLog: [
      for (final a in data.ashaLog) a.copyWith(planId: gone(a.planId, plans) ? () => null : null, contactId: gone(a.contactId, contacts) ? () => null : null),
    ],
  );

  final Prefs prefs;
  switch (validatePrefs(body['prefs'], latest, 'prefs')) {
    case BadField(:final field):
      return BackupRefused(BackupError.invalid, field);
    case Valid(:final value):
      prefs = value;
  }

  final exportedAt = file['exportedAt'];
  return BackupRead(data: migrate(data, schema.toInt()), prefs: prefs, exportedAt: exportedAt is String ? exportedAt : '');
}

/// How many rows of each kind a file holds, keyed by the stored name (`profiles`, `logs`...).
Map<String, int> backupCounts(AppData data) => {for (final kind in Kind.values) kind.name: data.of(kind).length};

/// "Add as new profiles": every id is renewed. Returns null past the profile limit.
AppData? addAsNewProfiles(AppData current, AppData incoming) {
  if (current.profiles.length + incoming.profiles.length > maxProfiles) return null;
  final stocked = {for (final item in incoming.items) item.id};
  bool has(Object? id) => stocked.contains(id);
  final ids = <String, String>{};
  String renew(Object? old) => ids.putIfAbsent(old! as String, newId);

  Map<String, Object?> renewed(Kind kind, Map<String, Object?> row) {
    final next = {...row, 'id': renew(row['id'])};
    if (row.containsKey('profileId')) next['profileId'] = renew(row['profileId']);
    switch (kind) {
      case Kind.profiles:
        if (row['products'] case final Map<Object?, Object?> products) {
          if (products['supply'] case final Map<Object?, Object?> supply) {
            // A link to stock that is not in the file is dropped.
            next['products'] = {
              ...products,
              'supply': {for (final e in supply.entries.where((e) => has(e.value))) e.key: renew(e.value)},
            };
          }
        }
      case Kind.logs:
        next['doses'] = [
          for (final d in row['doses']! as List) {...d as Map<String, Object?>, 'itemId': renew(d['itemId'])},
        ];
      case Kind.routines:
        if (row['supplyId'] != null) next['supplyId'] = renew(row['supplyId']);
      case Kind.ticks:
        next['itemId'] = renew(row['itemId']);
        next.remove('supplyId');
        if (has(row['supplyId'])) next['supplyId'] = renew(row['supplyId']);
      case Kind.visits || Kind.ashaLog:
        if (row['planId'] != null) next['planId'] = renew(row['planId']);
        if (row['contactId'] != null) next['contactId'] = renew(row['contactId']);
      default:
        break;
    }
    return next;
  }

  return AppData.fromLists((kind) => [...current.of(kind), for (final row in incoming.of(kind)) kind.fromJson(renewed(kind, row.toJson()))]);
}
