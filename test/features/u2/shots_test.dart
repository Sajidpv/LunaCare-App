import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:lunacare/core/fonts.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/harness.dart';

void main() {
  for (final (name, w, h, theme, lang) in const [
    ('light', 360.0, 3000.0, ThemePref.light, Lang.en),
    ('mldark', 360.0, 3200.0, ThemePref.dark, Lang.ml),
    ('wide', 1280.0, 2200.0, ThemePref.light, Lang.en),
  ]) {
    testWidgets(name, (tester) async {
      await tester.runAsync(FullFonts.load);
      await openApp(
        tester,
        data: seed(),
        size: Size(w, h),
        prefs: Prefs(onboarded: true, checkInAuto: false, activeProfileId: 'seed-p', theme: theme, lang: lang),
      );
      await tester.pump(const Duration(seconds: 1));
      await snapshot(tester, '/tmp/u2/new_$name.png');
    });
  }
}
