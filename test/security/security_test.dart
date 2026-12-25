import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/data/db/luna_db.dart';
import 'package:lunacare/data/db/native_db.dart';
import 'package:lunacare/domain/ics.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String read(String path) => File(path).readAsStringSync();

void main() {
  test('a replaced row leaves no readable copy in the database file', () async {
    sqfliteFfiInit();
    final dir = Directory.systemTemp.createTempSync('luna');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/t.db';
    final db = NativeDb(path, factory: databaseFactoryFfi);
    await db.open();
    await db.write(
      DbBatch(
        putRecords: [
          for (var i = 0; i < 50; i++) StoredRecord('r$i', {'p': 'PRIVATE-NOTE-' * 40}),
        ],
      ),
    );
    expect(latin1.decode(File(path).readAsBytesSync()), contains('PRIVATE-NOTE'));
    await db.write(
      DbBatch(
        clearRecords: true,
        putRecords: [
          const StoredRecord('r0', {'iv': 'x', 'ct': 'y'}),
        ],
      ),
    );
    db.close();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    for (final file in dir.listSync().whereType<File>()) {
      expect(latin1.decode(file.readAsBytesSync()), isNot(contains('PRIVATE-NOTE')), reason: file.path);
    }
  });

  test('an id from a backup cannot start a new line in a calendar file', () {
    final text = buildIcs(const [IcsEvent(uid: 'a\r\nATTACH:x', title: 't', start: '2026-01-01')], DateTime.utc(2026));
    expect(text, contains('UID:aATTACH:x\r\n'));
  });

  test('the Android release has no network, backup, cleartext or web links', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, isNot(contains('uses-permission')));
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:usesCleartextTraffic="false"'));
    expect(manifest, isNot(contains('android.intent.category.BROWSABLE')));
    expect(manifest, isNot(contains('android:debuggable')));
    expect(RegExp('android:exported="true"').allMatches(manifest), hasLength(1));
  });

  test('release builds are shrunk and obfuscated, and the web has no source maps', () {
    final gradle = read('android/app/build.gradle.kts');
    expect(gradle, contains('isMinifyEnabled = true'));
    expect(gradle, contains('isShrinkResources = true'));
    for (final script in ['tool/build_android.sh', 'tool/build_ios.sh']) {
      expect(read(script), allOf(contains('--obfuscate'), contains('--split-debug-info')));
    }
    expect(read('tool/build_web.sh'), contains('--no-source-maps'));
    expect(read('tool/postbuild.dart'), contains(".endsWith('.map')"));
  });

  test('every host file sends the security headers', () {
    for (final file in ['web/.htaccess', 'web/_headers']) {
      final text = read(file);
      for (final needed in ['{{CSP}}', "frame-ancestors 'none'", 'nosniff', 'DENY', 'no-referrer', 'Strict-Transport-Security']) {
        expect(text, contains(needed), reason: file);
      }
    }
  });

  test('nothing is logged in a release build', () {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final line in file.readAsLinesSync()) {
        if (RegExp(r'(?<![\w.])(print|debugPrint|log)\(').hasMatch(line)) {
          expect(line, contains('kDebugMode'), reason: file.path);
        }
      }
    }
  });
}
