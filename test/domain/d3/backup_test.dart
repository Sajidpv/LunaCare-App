/// Port of tests/unit/backup.test.ts.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/data/backup.dart';
import 'package:lunacare/data/migrate.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';
import 'support.dart';

const passphrase = 'long enough phrase';

Future<String> plain() => createBackup(sample(), const Prefs(), exportedAt: exportedAt);

Future<ParsedBackup> tamper(void Function(dynamic file) change) async {
  final file = jsonDecode(await plain());
  change(file);
  return parseBackup(jsonEncode(file), today: today);
}

void main() {
  test('round trips unprotected and protected', () async {
    final open = read(await parseBackup(await plain(), today: today));
    expect(open.data, sample());
    expect(open.prefs, const Prefs());
    expect(open.exportedAt, exportedAt);
    final text = await createBackup(sample(), const Prefs(), exportedAt: exportedAt, passphrase: passphrase, iterations: 10);
    expect(text, isNot(contains('secret note')));
    expect(read(await parseBackup(text, today: today, passphrase: passphrase)).data, sample());
    expect(reason(await parseBackup(text, today: today)), BackupError.needPassphrase);
    expect(reason(await parseBackup(text, today: today, passphrase: '')), BackupError.needPassphrase);
    expect(reason(await parseBackup(text, today: today, passphrase: 'wrong phrase!')), BackupError.wrongPassphrase);
  });

  test('refuses a short passphrase', () async {
    await expectLater(createBackup(sample(), const Prefs(), exportedAt: exportedAt, passphrase: 'short'), throwsArgumentError);
  });

  test('refuses truncated, foreign, oversize and newer files', () async {
    final text = await plain();
    expect(reason(await parseBackup(text.substring(0, 100), today: today)), BackupError.notJson);
    expect(reason(await parseBackup('{"app":"other"}', today: today)), BackupError.notThinkal);
    expect(reason(await parseBackup('[]', today: today)), BackupError.notThinkal);
    expect(reason(await parseBackup('x' * (21 * 1024 * 1024), today: today)), BackupError.tooLarge);
    expect(reason(await tamper((f) => f['schema'] = 2)), BackupError.newer);
    expect(reason(await tamper((f) => f['format'] = 2)), BackupError.newer);
    expect(field(await tamper((f) => f['format'] = '1')), 'format');
    expect(field(await tamper((f) => f['encrypted'] = null)), 'encrypted');
    expect(field(await tamper((f) => f['data'] = [])), 'data');
    final sealed = jsonDecode(await plain()) as Map..['encrypted'] = true;
    expect(field(await parseBackup(jsonEncode(sealed), today: today, passphrase: passphrase)), 'kdf');
  });

  test('names the first bad field', () async {
    expect(field(await tamper((f) => f['data']['logs'][0]['tempC'] = 99)), 'logs[0].tempC');
    expect(field(await tamper((f) => f['data']['periods'][1]['start'] = '2026-02-30')), 'periods[1].start');
    expect(field(await tamper((f) => f['data']['plans'][0]['profileId'] = 'ghost')), 'plans[0].profileId');
    expect(field(await tamper((f) => (f['data']['logs'] as List).add({...f['data']['logs'][0] as Map, 'id': 'again'}))), 'logs[1].date');
    expect(field(await tamper((f) => (f['data'] as Map).remove('items'))), 'items');
    expect(field(await tamper((f) => f['data']['checkins'] = null)), 'checkins');
    expect(field(await tamper((f) => f['data']['periods'][0]['end'] = null)), 'periods[0].end');
    expect(field(await tamper((f) => f['data']['plans'][0]['id'] = 'i1')), 'plans[0].id');
    expect(field(await tamper((f) => (f['data'] as Map).remove('prefs'))), 'prefs');
    expect(field(await tamper((f) => f['data']['prefs']['autoLockMin'] = 2)), 'prefs.autoLockMin');
  });

  test('keeps what a browser writes, whole numbers included', () async {
    final result = read(
      await tamper((f) {
        f['data']['logs'][0]['pain'] = 2.0;
        f['data']['logs'][0]['somethingElse'] = true;
      }),
    );
    expect(jsonEncode(result.data.logs.single.toJson()['pain']), '2');
    expect(result.data, sample());
  });

  test('enforces the 8-profile limit', () async {
    final nine = await tamper((f) {
      for (var i = 2; i <= 9; i++) {
        (f['data']['profiles'] as List).add(profile.copyWith(id: 'p$i').toJson());
      }
    });
    expect(field(nine), 'profiles');

    final current = sample().copyWith(
      profiles: [
        for (final id in ['a', 'b', 'c', 'd', 'e', 'f', 'g']) profile.copyWith(id: id),
      ],
    );
    final merged = addAsNewProfiles(current, sample())!;
    expect(merged.profiles, hasLength(8));
    final added = merged.profiles[7];
    expect(added.id, isNot('p1'));
    expect(merged.periods.last.profileId, added.id);
    expect(addAsNewProfiles(merged, sample()), isNull);
  });

  test('is unharmed by __proto__ keys', () async {
    final text = (await plain()).replaceFirst('"dismissed":{}', '"__proto__":{"polluted":1},"dismissed":{"__proto__":"x"}');
    final result = read(await parseBackup(text, today: today));
    expect(result.data.profiles.first.dismissed, isEmpty);
    expect(result.data.profiles.first.toJson(), isNot(contains('__proto__')));
  });

  test('runs migrations in order', () {
    final table = <int, Migration>{1: (d) => d.copyWith(plans: [])};
    expect(migrate(sample(), 1, to: 2, table: table).plans, isEmpty);
    expect(() => migrate(sample(), 2, to: 3, table: table), throwsStateError);
  });

  test('counts every kind', () {
    final counts = backupCounts(sample());
    expect(counts.keys, Kind.values.map((k) => k.name));
    expect(counts['periods'], 3);
    expect(counts['asks'], 0);
    expect(backupFileName(today), 'lunacare-2026-12-22.json');
  });

  group('the web app\'s own file', () {
    final fixture = jsonDecode(File('test/fixtures/compat.json').readAsStringSync()) as Map<String, dynamic>;
    final file = fixture['backup'] as String;
    final secret = fixture['passphrase'] as String;

    test('restores, every field as the web app stored it', () async {
      final result = read(await parseBackup(file, today: today, passphrase: secret));
      final rows = {for (final r in fixture['sealed']['records'] as List) (r as Map)['id']};
      expect(result.data.profiles.single.name, 'Anju');
      expect(result.data.periods, hasLength(6));
      expect(result.exportedAt, '2026-12-22T05:10:00.000Z');
      // The plain database holds the same records, apart from the made ids of the list items.
      final plainRows = {for (final r in fixture['plain']['records'] as List) (r as Map)['id']: r['payload']['p']['value']};
      var compared = 0;
      for (final kind in Kind.values) {
        for (final row in result.data.of(kind)) {
          expect(rows, contains(row.id));
          if (!plainRows.containsKey(row.id)) continue;
          compared++;
          expect(jsonDecode(jsonEncode(row.toJson())), plainRows[row.id], reason: row.id);
        }
      }
      expect(compared, greaterThan(8));
      expect(reason(await parseBackup(file, today: today, passphrase: 'not the passphrase')), BackupError.wrongPassphrase);
    });

    test('and one made here has the same JSON fields', () async {
      final web = jsonDecode(file) as Map<String, dynamic>;
      final opened = read(await parseBackup(file, today: today, passphrase: secret));
      final made = jsonDecode(await createBackup(opened.data, opened.prefs, exportedAt: opened.exportedAt, passphrase: secret)) as Map<String, dynamic>;
      expect(made.keys.toList(), web.keys.toList());
      for (final key in ['app', 'format', 'schema', 'exportedAt', 'encrypted']) {
        expect(made[key], web[key]);
      }
      expect((made['kdf'] as Map).keys.toList(), (web['kdf'] as Map).keys.toList());
      for (final key in ['name', 'hash', 'iterations']) {
        expect(made['kdf'][key], web['kdf'][key]);
      }
      expect(base64.decode(made['kdf']['salt'] as String), hasLength(16));
      expect(base64.decode(made['iv'] as String), hasLength(12));
      expect(read(await parseBackup(jsonEncode(made), today: today, passphrase: secret)).data, opened.data);

      final open = jsonDecode(await createBackup(opened.data, opened.prefs, exportedAt: opened.exportedAt)) as Map<String, dynamic>;
      expect(open.keys.toList(), ['app', 'format', 'schema', 'exportedAt', 'encrypted', 'data']);
      expect((open['data'] as Map).keys.toList(), ['prefs', ...Kind.values.map((k) => k.name)]);
    });

    test('a file made under the old name opens', () async {
      final old = (await plain()).replaceFirst('"app":"lunacare"', '"app":"thinkal"');
      expect(await parseBackup(old, today: today), isA<BackupRead>());
    });
  });
}
