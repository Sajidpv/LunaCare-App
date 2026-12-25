/// Port of tests/unit/crypto.test.ts, over SQLite.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/data/crypto.dart';
import 'package:lunacare/data/db/luna_db.dart';
import 'package:lunacare/data/store.dart';
import 'package:lunacare/domain/models.dart';

import '../helpers/memory_db.dart';
import '../helpers/sample.dart';

void main() {
  var clock = 1000000;
  late String path;
  late FailingDb db;
  final open = <LunaStore>[];

  Future<LunaStore> fresh() async {
    db = FailingDb(fileDb(path));
    final store = LunaStore(db: db, iterations: 10, now: () => clock);
    open.add(store);
    await store.open();
    return store;
  }

  Future<LunaStore> seeded() async {
    path = tempDbPath();
    final store = await fresh();
    await store.commit(putAll(sample()));
    return store;
  }

  Future<String> dump(LunaStore s) async => jsonEncode([for (final r in (await s.db.read()).records) r.payload]);
  Plan plan(String id) => sample().plans.first.copyWith(id: id);

  tearDown(() {
    for (final s in open) {
      s.close();
    }
    open.clear();
  });

  group('crypto', () {
    test('round trips and binds data to its record id', () async {
      final key = await importDek(generateDek());
      final a = await encryptText(key, 'ആർത്തവം', 'thinkal:1:a');
      final b = await encryptText(key, 'ആർത്തവം', 'thinkal:1:a');
      expect(a.iv, isNot(b.iv));
      expect(a.ct, isNot(b.ct));
      expect(await decryptText(key, a, 'thinkal:1:a'), 'ആർത്തവം');
      await expectLater(decryptText(key, a, 'thinkal:1:b'), throwsA(anything));
    });

    test('unwraps only with the right secret', () async {
      final dek = generateDek();
      final wrap = await wrapDek(dek, '123456', 10);
      expect(await unwrapDek(wrap, '123456', 10), dek);
      expect(await unwrapDek(wrap, '654321', 10), isNull);
    });

    test('makes and normalises recovery codes', () {
      final code = generateRecoveryCode();
      expect(code, matches(RegExp(r'^[0-9A-HJKMNP-TV-Z]{20}$')));
      expect(formatRecoveryCode(code).split(' '), hasLength(5));
      expect(normalizeRecoveryCode(' oil0-abcd '), '0110ABCD');
    });

    test('doubles the delay up to 15 minutes', () {
      expect([4, 5, 6, 7, 30].map(retryDelayMs), [0, 30000, 60000, 120000, 900000]);
    });
  });

  group('store', () {
    test('keeps data across a reopen', () async {
      final store = await seeded();
      await store.setPrefs((p) => p.copyWith(lang: Lang.ml));
      final again = await fresh();
      expect(again.state.status, StoreStatus.ready);
      expect(again.state.prefs.lang, Lang.ml);
      expect(again.state.data, sample());
    });

    test("keeps another tab's preference changes", () async {
      final first = await seeded();
      final second = await fresh();
      await first.setPrefs((p) => p.copyWith(lang: Lang.ml));
      await second.setPrefs((p) => p.copyWith(theme: ThemePref.dark));
      final again = await fresh();
      expect(again.state.prefs, const Prefs(lang: Lang.ml, theme: ThemePref.dark));
    });

    test('encrypts everything with a PIN and unlocks again', () async {
      final store = await seeded();
      expect(await dump(store), contains('secret note'));
      await store.enablePin('123456');
      final raw = await dump(store);
      for (final secret in ['secret note', 'Anju', '2026-09', 'periods', 'profileId']) {
        expect(raw, isNot(contains(secret)));
      }
      final again = await fresh();
      expect(again.state.status, StoreStatus.locked);
      expect(again.state.data.profiles, isEmpty);
      expect(await again.unlock('000000'), isA<Refused>().having((r) => r.wait, 'wait', false));
      expect(await again.unlock('123456'), isA<Unlocked>());
      expect(again.state.data.logs.first.note, contains('secret note'));
      await again.commit([Put(plan('new'))]);
      expect(await dump(again), isNot(contains('Kochi')));
    });

    test('makes wrong guesses wait after five failures', () async {
      final store = await seeded();
      await store.enablePin('123456');
      await store.lock();
      for (var i = 0; i < 5; i++) {
        await store.unlock('000000');
      }
      final wait = await store.unlock('123456') as Refused;
      expect((wait.wait, wait.retryAt), (true, clock + 30000));
      clock += 30000;
      expect(await store.unlock('123456'), isA<Unlocked>());
    });

    test('recovers with the code, which is then replaced', () async {
      final store = await seeded();
      final code = await store.enablePin('123456');
      await store.lock();
      expect(await store.recover('0' * 20, '222222'), isNull);
      expect(await store.recover(formatRecoveryCode(code).toLowerCase(), '222222'), isNotNull);
      expect(store.state.data.periods, hasLength(3));
      await store.lock();
      expect(await store.recover(code, '333333'), isNull);
      expect(await store.unlock('222222'), isA<Unlocked>());
    });

    test('changes and removes the PIN', () async {
      final store = await seeded();
      await store.enablePin('123456');
      final before = await dump(store);
      expect(await store.changePin('999999', '222222'), isA<Refused>());
      expect(await store.changePin('123456', '222222'), isA<Unlocked>());
      expect(await dump(store), before);
      expect(await store.disablePin('222222'), isA<Unlocked>());
      expect(await dump(store), contains('secret note'));
      expect(store.state.pinEnabled, isFalse);
    });

    test('leaves plaintext readable if turning the PIN on is interrupted', () async {
      final store = await seeded();
      db.failNext = true;
      await expectLater(store.enablePin('123456'), throwsA(anything));
      final again = await fresh();
      expect((again.state.status, again.state.pinEnabled), (StoreStatus.ready, false));
      expect(again.state.data.periods, hasLength(3));
    });

    test('rolls memory back when a write fails', () async {
      final store = await seeded();
      db.failNext = true;
      final saving = store.commit([Put(plan('lost'))]);
      expect(store.state.data.plans, hasLength(2));
      expect(await saving, isFalse);
      await store.flush();
      expect(store.state.saveError, isTrue);
      expect(store.state.data.plans, hasLength(1));
    });

    test('never lets a stale copy write plaintext after a PIN is set', () async {
      final first = await seeded();
      final stale = await fresh();
      await first.enablePin('123456');
      expect(await stale.commit([Put(plan('x'))]), isFalse);
      expect(await dump(first), isNot(contains('Kochi')));
    });

    test('erases everything', () async {
      final store = await seeded();
      await store.enablePin('123456');
      await store.eraseAll();
      final DbSnapshot(:meta, :records) = await store.db.read();
      expect(records, isEmpty);
      // Only the mark that stops another tab writing with the erased key may remain.
      expect(meta.keys.where((k) => !k.startsWith('retired:')), isEmpty);
      expect((store.state.status, store.state.pinEnabled), (StoreStatus.ready, false));
    });

    test('refuses a database from a newer version', () async {
      final store = await seeded();
      await store.db.write(const DbBatch(putMeta: {'schemaVersion': 99}));
      final again = await fresh();
      expect((again.state.status, again.state.error), (StoreStatus.error, StoreError.newer));
    });

    test('keeps rows it cannot read, also through a PIN change', () async {
      final store = await seeded();
      await store.db.write(
        const DbBatch(
          putRecords: [
            StoredRecord('z', {
              'p': {
                'kind': 'future',
                'value': {'id': 'z', 'x': 'kept'},
              },
            }),
          ],
        ),
      );
      final again = await fresh();
      expect(again.unreadable, 1);
      expect(again.state.data.periods, hasLength(3));
      await again.enablePin('123456');
      await again.disablePin('123456');
      expect(await dump(again), contains('kept'));
    });
  });
}
