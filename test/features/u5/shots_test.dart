/// Pictures of the Cycles page, to look at beside tool/old_shot.mjs. Written only when
/// asked for: flutter test --dart-define=SHOTS=/tmp/u5
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/fonts.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/harness.dart';

const _out = String.fromEnvironment('SHOTS');

AppData _load(String path) {
  final json = (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, Object?>();
  return AppData.fromLists((k) => [for (final x in json[k.name] as List? ?? const []) k.fromJson((x as Map).cast())]);
}

void main() {
  for (final rich in const [false, true]) {
    for (final (w, h, theme, lang) in [
      (360.0, rich ? 9000.0 : 4200.0, ThemePref.light, Lang.en),
      (360.0, rich ? 10000.0 : 4600.0, ThemePref.dark, Lang.ml),
      (1280.0, rich ? 6000.0 : 3000.0, ThemePref.light, Lang.en),
    ]) {
      final name = '${rich ? 'rich_' : ''}new_${theme.name}_${lang.name}_${w.toInt()}';
      testWidgets(name, (tester) async {
        await tester.runAsync(FullFonts.load);
        await openApp(
          tester,
          location: '/cycles',
          data: rich ? _load('$_out/rich.json') : seed(),
          size: Size(w, h),
          prefs: Prefs(onboarded: true, checkInAuto: false, activeProfileId: 'seed-p', theme: theme, lang: lang),
        );
        await tester.pump(const Duration(seconds: 1));
        await snapshot(tester, '$_out/$name.png');
      }, skip: _out.isEmpty);
    }
  }
}
