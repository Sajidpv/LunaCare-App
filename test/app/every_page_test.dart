/// Every address at the smallest width with text at twice the size, in Malayalam (the longer
/// words) and English: nothing runs over its box, and every page has a title that a screen
/// reader is given first.
library;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/routes.dart';
import 'package:lunacare/domain/models.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/harness.dart';

const _views = ['profile', 'cycle', 'display', 'privacy', 'reminders', 'backup', 'install', 'erase'];

AppData _pregnant() {
  final data = seed();
  final p = data.profiles.first;
  return data.copyWith(
    periods: [],
    profiles: [
      p.copyWith(stage: Stage.pregnant, showFertile: false, pregnancy: () => const PregnancyInfo(basis: PregnancyBasis.lmp, date: '2026-05-26', startedOn: '2026-12-01')),
    ],
  );
}

void main() {
  final cycling = [for (final path in Routes.all) if (path != Routes.welcome) path, '/daily?view=edit', for (final v in _views) '/settings#$v', '/nothing-here'];
  final pregnant = [Routes.today, Routes.calendar, Routes.cycles, Routes.kit, Routes.doctor, for (final path in Routes.all) if (path.startsWith(Routes.weeks)) path];

  for (final lang in Lang.values) {
    testWidgets('the welcome page fits 320 px at 200% in ${lang.name}', (tester) async {
      await openApp(tester, location: Routes.welcome, prefs: Prefs(lang: lang), size: const Size(320, 640), textScale: 2);
      expect(tester.takeException(), isNull);
    });

    for (final (stage, paths, data) in [('cycling', cycling, seed), ('pregnant', pregnant, _pregnant)]) {
      for (final path in paths) {
        testWidgets('$stage $path fits 320 px at 200% in ${lang.name}', (tester) async {
          final handle = tester.ensureSemantics();
          await openApp(
            tester,
            location: path,
            data: data(),
            prefs: Prefs(onboarded: true, checkInAuto: false, lang: lang),
            size: const Size(320, 640),
            textScale: 2,
          );
          expect(tester.takeException(), isNull);
          // All of the page, not only what is in view at first.
          final scroll = find.byType(Scrollable);
          if (scroll.evaluate().isNotEmpty) {
            for (var i = 0; i < 6; i++) {
              await tester.drag(scroll.first, const Offset(0, -900), warnIfMissed: false);
              await tester.pump(const Duration(milliseconds: 300));
              expect(tester.takeException(), isNull);
            }
          }
          var titles = 0;
          void visit(SemanticsNode node) {
            if (node.getSemanticsData().headingLevel == 1) titles++;
            node.visitChildren((child) {
              visit(child);
              return true;
            });
          }

          visit(tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!);
          expect(titles, 1, reason: 'one title for a screen reader');
          handle.dispose();
        });
      }
    }
  }
}
