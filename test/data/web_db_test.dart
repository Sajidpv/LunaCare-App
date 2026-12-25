/// The real IndexedDB, with a database as the Next.js build leaves it.
/// Run: flutter test --platform chrome test/data/web_db_test.dart
@TestOn('browser')
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/ids.dart';
import 'package:lunacare/data/crypto.dart';
import 'package:lunacare/data/db/luna_db.dart';
import 'package:lunacare/data/store.dart';

import '../helpers/compat_fixture.dart';
import '../helpers/sample.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> imported(Map<String, Object?> dump) async {
    final name = 'test-${newId()}';
    final db = LunaDb(name);
    await db.write(
      DbBatch(
        putMeta: {for (final m in (dump['meta']! as List).cast<Map<String, Object?>>()) m['key']! as String: m['value']},
        putRecords: [for (final r in (dump['records']! as List).cast<Map<String, Object?>>()) StoredRecord(r['id']! as String, (r['payload']! as Map).cast())],
      ),
    );
    db.close();
    return name;
  }

  final fixture = (jsonDecode(compatFixture) as Map).cast<String, Object?>();

  test('opens a database without a PIN', () async {
    final store = LunaStore(db: LunaDb(await imported((fixture['plain']! as Map).cast())));
    await store.open();
    expect(store.state.status, StoreStatus.ready);
    expect(store.unreadable, 0);
    expect(store.state.data.profiles.single.name, 'Anju');
    expect(store.state.data.periods, hasLength(6));
    store.close();
  });

  test('opens a database with a PIN, and with the recovery code', () async {
    final name = await imported((fixture['sealed']! as Map).cast());
    final store = LunaStore(db: LunaDb(name));
    await store.open();
    expect(store.state.status, StoreStatus.locked);
    expect(await store.unlock('000000'), isA<Refused>());
    expect(await store.unlock(fixture['pin']! as String), isA<Unlocked>());
    expect(store.unreadable, 0);
    expect(store.state.data.logs.single.note, 'Quiet seed note');
    await store.lock();
    expect(await store.recover(fixture['code']! as String, '314159'), isNotNull);
    expect(store.state.data.plans.single.title, 'Temple visit');
    store.close();
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('writes rows of the same shape', () async {
    final db = LunaDb('test-${newId()}');
    final store = LunaStore(db: db, iterations: 10);
    await store.open();
    await store.commit(putAll(sample()));
    final rows = {for (final r in (await db.read()).records) r.id: r.payload};
    expect(
      jsonEncode(rows['i1']),
      jsonEncode({
        'p': {'kind': 'items', 'value': sample().items.single.toJson()},
      }),
    );
    expect((rows['per-2026-09-01']!['p']! as Map)['value'], isNot(contains('bleedThrough')));
    await store.enablePin('123456');
    final sealed = (await db.read()).records;
    expect(sealed.every((r) => r.payload.keys.toSet().containsAll(['iv', 'ct']) && r.payload.length == 2), isTrue);
    expect(isValidPin('123456'), isTrue);
    store.close();
  });

  test('a stale tab cannot write plain text after a PIN is set, and hears of changes', () async {
    final name = 'test-${newId()}';
    final a = LunaStore(db: LunaDb(name), iterations: 10);
    final b = LunaStore(db: LunaDb(name), iterations: 10);
    await a.open();
    await b.open();
    await a.commit(putAll(sample()));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(b.state.data.plans, hasLength(1));
    await a.enablePin('123456');
    await b.commit([Put(sample().plans.single.copyWith(id: 'x'))]);
    expect(jsonEncode([for (final r in (await a.db.read()).records) r.payload]), isNot(contains('Kochi')));
    a.close();
    b.close();
  });
}
