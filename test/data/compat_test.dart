/// What the Next.js build wrote, read by the phone's own database and cryptography.
/// The same through the browser: web_db_test.dart, and end to end: tool/e2e/compat.mjs.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/data/crypto.dart';
import 'package:lunacare/data/db/luna_db.dart';
import 'package:lunacare/data/store.dart';

import '../helpers/memory_db.dart';

void main() {
  final fixture = (jsonDecode(File('test/fixtures/compat.json').readAsStringSync()) as Map).cast<String, Object?>();
  Map<String, Object?> obj(Object? v) => (v! as Map).cast();

  test('records sealed with a PIN', () async {
    final dump = obj(fixture['sealed']);
    final db = fileDb(tempDbPath());
    await db.write(
      DbBatch(
        putMeta: {for (final m in dump['meta']! as List) obj(m)['key']! as String: obj(m)['value']},
        putRecords: [for (final r in dump['records']! as List) StoredRecord(obj(r)['id']! as String, obj(obj(r)['payload']))],
      ),
    );
    final store = LunaStore(db: db);
    await store.open();
    expect(store.state.status, StoreStatus.locked);
    expect(await store.unlock(fixture['pin']! as String), isA<Unlocked>());
    expect(store.unreadable, 0);
    expect(store.state.data.profiles.single.name, 'Anju');
    // Every field came through: writing it again gives the same JSON.
    final plain = {for (final r in obj(fixture['plain'])['records']! as List) obj(r)['id']: obj(obj(obj(r)['payload'])['p'])['value']};
    for (final p in putAll(store.state.data)) {
      if (plain.containsKey(p.id)) expect(jsonDecode(jsonEncode(p.value.toJson())), plain[p.id], reason: p.id);
    }
    store.close();
  });

  test('a backup file sealed with a passphrase', () async {
    final file = obj(jsonDecode(fixture['backup']! as String));
    final kdf = obj(file['kdf']);
    final key = await deriveKey(fixture['passphrase']! as String, base64.decode(kdf['salt']! as String), (kdf['iterations']! as num).toInt());
    final text = await decryptText(key, Sealed(iv: file['iv']! as String, ct: file['data']! as String), 'thinkal:backup:1');
    expect(obj(jsonDecode(text)).keys, containsAll(['prefs', 'profiles', 'periods', 'logs']));
  });
}
