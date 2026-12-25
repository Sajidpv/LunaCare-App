/// Shows a real page of the app, with the real store over SQLite in memory.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/app.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/data/store.dart';
import 'package:lunacare/domain/models.dart';
import 'package:material_ui/material_ui.dart';

import 'memory_db.dart';
import 'sample.dart';

/// The day used by the web app's own tests.
final testNow = DateTime(2026, 12, 22, 10, 40);

class Harness {
  Harness(this.tester, this.store);
  final WidgetTester tester;
  final LunaStore store;

  AppData get data => store.state.data;

  /// Runs real time for the database, then draws.
  Future<void> settle() async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(finder);
    await settle();
  }
}

/// Fonts are the real ones, so that text takes the room it takes in the app.
Future<void> loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(rootBundle.load('assets/fonts/$f.ttf'));
    }
    await loader.load();
  }

  await family('AnekLatin', ['AnekLatin']);
  await family('BalooLatin', ['BalooLatin-600', 'BalooLatin-700']);
  await family('AnekFull', ['AnekFull']);
  await family('BalooFull', ['BalooFull-600', 'BalooFull-700']);
}

/// Opens the app at [location]. [data] null: a first visit.
Future<Harness> openApp(
  WidgetTester tester, {
  String location = '/',
  AppData? data,
  Prefs prefs = const Prefs(onboarded: true, checkInAuto: false),
  Size size = const Size(360, 740),
  double textScale = 1,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  wallClock = () => testNow;
  addTearDown(() => wallClock = DateTime.now);
  late LunaStore store;
  await tester.runAsync(() async {
    await loadFonts();
    await Strings.load(Lang.en);
    await Strings.load(Lang.ml);
    store = LunaStore(db: fileDb(tempDbPath()), iterations: 10, now: () => testNow.millisecondsSinceEpoch);
    await store.open();
    if (data != null) {
      await store.commit(putAll(data));
      await store.setPrefs((_) => prefs);
    }
  });
  await tester.pumpWidget(LunaApp(store: store, initialLocation: location, now: () => testNow));
  final h = Harness(tester, store);
  await h.settle();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async => store.close());
  });
  return h;
}

AppData withProfile(Profile Function(Profile p) change) => sample().copyWith(profiles: [change(profile)]);

/// Writes what is on screen to [path], to look at beside a picture from tool/old_shot.mjs.
/// For a whole page give [openApp] a tall size.
Future<void> snapshot(WidgetTester tester, String path) async {
  final layer = tester.binding.renderViews.single.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final data = await image.toByteData(format: ImageByteFormat.png);
    final file = File(path)..parent.createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// The invented data of tool/e2e/seed.mjs, which tool/old_shot.mjs also shows.
AppData seed() {
  final json = (jsonDecode(File('test/fixtures/seed.json').readAsStringSync()) as Map).cast<String, Object?>();
  return AppData.fromLists((k) => [for (final x in json[k.name] as List? ?? const []) k.fromJson((x as Map).cast())]);
}
