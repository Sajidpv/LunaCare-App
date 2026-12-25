/// Package U1: the log sheet, saving periods and their questions.
// Sheets are opened and left open while the test answers them.
// ignore_for_file: unawaited_futures
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/page.dart';
import 'package:lunacare/core/fonts.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/shared/day_log.dart';
import 'package:lunacare/features/shared/log_sheet.dart';
import 'package:lunacare/features/shared/period_save.dart';
import 'package:lunacare/features/shared/period_sheet.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart' hide Flow;

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const today = '2026-12-22';
const ready = Prefs(onboarded: true, checkInAuto: false);

extension on Harness {
  BuildContext get page => tester.element(find.byType(AppFrame));

  Future<void> show(Future<void> Function(BuildContext) sheet) async {
    sheet(page);
    await settle();
  }

  Future<void> press(String text) => tap(find.text(text).last);
  DayLog? dayLog(String date) => data.logs.where((l) => l.profileId == 'p1' && l.date == date).firstOrNull;
}

/// The field under [label].
Finder field(String label) => find.descendant(of: find.ancestor(of: find.text(label), matching: find.byType(FieldFrame)).first, matching: find.byType(TextField));

Future<void> write(Harness h, String label, String text) async {
  await h.tester.ensureVisible(field(label).first);
  await h.tester.enterText(field(label).first, text);
  await h.settle();
}

void main() {
  testWidgets('a note of one day is saved, and Undo removes it', (tester) async {
    final h = await openApp(tester, data: sample());
    await h.show((c) => showLogSheet(c, today));
    expect(find.textContaining('Notes for'), findsOneWidget);
    await h.press('Cramps');
    await write(h, 'Sleep (hours)', '7.5');
    await h.press('Save');
    expect(find.textContaining('Notes for'), findsNothing);
    expect(h.dayLog(today)!.toJson(), containsPair('symptoms', ['cramps']));
    expect(h.dayLog(today)!.sleepH, 7.5);
    expect(h.dayLog(today)!.toJson().keys, isNot(contains('soaking')));
    await h.press('Undo');
    expect(h.dayLog(today), isNull);
  });

  testWidgets('numbers out of range are not saved', (tester) async {
    final h = await openApp(tester, data: sample());
    await h.show((c) => showLogSheet(c, today));
    await write(h, 'Sleep (hours)', '30');
    await h.press('Save');
    expect(find.text('Enter a number from 0 to 24.'), findsOneWidget);
    expect(h.dayLog(today), isNull);
  });

  testWidgets('clearing everything removes the day', (tester) async {
    final data = sample().copyWith(logs: [log(today).copyWith(pain: () => 2)]);
    final h = await openApp(tester, data: data);
    await h.show((c) => showLogSheet(c, today));
    await h.press('Strong');
    await h.press('Save');
    expect(h.dayLog(today), isNull);
  });

  testWidgets('a flow on a new day asks about a period', (tester) async {
    final h = await openApp(tester, data: sample());
    await h.show((c) => showLogSheet(c, today));
    await h.press('Medium');
    await h.press('Save');
    expect(find.text('Did a period start on this day?'), findsOneWidget);
    await h.press('Yes, a period started');
    expect(h.data.periods.map((p) => p.start), contains(today));
    expect(h.dayLog(today)!.flow, Flow.medium);
    expect(find.textContaining('Notes for'), findsNothing);
  });

  testWidgets('"No, just this day" keeps only the note; spotting does not ask', (tester) async {
    final h = await openApp(tester, data: sample());
    await h.show((c) => saveDayLog(c, today, (l) => l.copyWith(flow: () => Flow.light)));
    await h.press('No, just this day');
    expect(h.data.periods.map((p) => p.start), isNot(contains(today)));
    await h.show((c) => saveDayLog(c, '2026-12-20', (l) => l.copyWith(flow: () => Flow.spotting)));
    expect(find.text('Did a period start on this day?'), findsNothing);
    expect(h.dayLog('2026-12-20')!.flow, Flow.spotting);
  });

  testWidgets('starts that are close are asked about; only spotting', (tester) async {
    final h = await openApp(tester, data: sample());
    final last = h.data.periods.map((p) => p.start).reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    ({bool saved, String? error})? result;
    final near = DateTime.parse(last).add(const Duration(days: 10)).toIso8601String().substring(0, 10);
    savePeriod(h.page, Period(id: 'n', profileId: 'p1', start: near), 'Started').then((r) => result = r);
    await h.settle();
    expect(find.text('Very close to another period'), findsOneWidget);
    await h.press('Only spotting');
    expect(result!.saved, isTrue);
    expect(h.dayLog(near)!.flow, Flow.spotting);
    expect(h.data.periods.length, 3);
  });

  testWidgets('starts that are close can be joined, after a second question', (tester) async {
    final h = await openApp(tester, data: sample());
    final last = h.data.periods.map((p) => p.start).reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    final near = DateTime.parse(last).add(const Duration(days: 10)).toIso8601String().substring(0, 10);
    savePeriod(h.page, Period(id: 'n', profileId: 'p1', start: near), 'Started');
    await h.settle();
    await h.press('Same period');
    await h.press('Join into one');
    expect(h.data.periods.length, 3);
    expect(h.data.periods.map((p) => p.start), isNot(contains(near)));
  });

  testWidgets('a new period needs a start date', (tester) async {
    final h = await openApp(tester, data: sample());
    await h.show(showPeriodSheet);
    // Once on the Today card behind the sheet, once as the sheet's title.
    expect(find.text('Started on another day'), findsNWidgets(2));
    await h.press('Save');
    expect(find.text('Choose the first day.'), findsOneWidget);
  });

  testWidgets('a period is deleted only after a yes, and Undo brings it back', (tester) async {
    final h = await openApp(tester, data: sample());
    final period = h.data.periods.last;
    await h.show((c) => showPeriodSheet(c, period: period));
    await h.press('Delete this period');
    await h.press('Delete');
    expect(h.data.periods.map((p) => p.id), isNot(contains(period.id)));
    await h.press('Undo');
    expect(h.data.periods.map((p) => p.id), contains(period.id));
  });

  testWidgets('dates that cannot be saved say why', (tester) async {
    final h = await openApp(tester, data: sample());
    await h.show((c) => showPeriodSheet(c, period: const Period(id: 'x', profileId: 'p1', start: '2026-12-20', end: '2026-12-10')));
    await h.press('Save');
    expect(find.text('The last day is before the first day.'), findsOneWidget);
    expect(h.data.periods.length, 3);
  });

  testWidgets('private parts are left out in discreet mode', (tester) async {
    final data = sample().copyWith(profiles: [profile.copyWith(showIntimacy: true, birthYear: () => 1990)]);
    final h = await openApp(tester, data: data, prefs: const Prefs(onboarded: true, checkInAuto: false, discreet: true));
    await h.show((c) => showLogSheet(c, today));
    expect(find.text('Sex'), findsNothing);
  });

  testWidgets('sex notes: added by an adult, and saved', (tester) async {
    final data = sample().copyWith(profiles: [profile.copyWith(birthYear: () => 1990, dismissed: {'pinAsk': '1'})]);
    final h = await openApp(tester, data: data);
    await h.show((c) => showLogSheet(c, today));
    await h.press('Add sex notes');
    await h.press('Unprotected');
    await h.press('Save');
    expect(h.dayLog(today)!.intimacy, Intimacy.unprotected);
  });

  testWidgets('a copper IUD used as emergency contraception can become her method', (tester) async {
    final data = sample().copyWith(profiles: [profile.copyWith(showIntimacy: true, birthYear: () => 1990)]);
    final h = await openApp(tester, data: data);
    await h.show((c) => showLogSheet(c, today));
    await h.press('Copper IUD');
    await h.press('Save');
    await h.press('Yes');
    expect(h.data.profiles.single.contra!.uses.single.method, MethodId.copper);
    expect(h.dayLog(today)!.ec, EcKind.iud);
    expect(find.textContaining('Notes for'), findsNothing);
  });

  testWidgets('all symptoms: search, choose, and her own word', (tester) async {
    final h = await openApp(tester, data: sample());
    await h.show((c) => showLogSheet(c, today));
    await h.press('All symptoms');
    await write(h, 'Search symptoms', 'zzz');
    await h.press("Add 'zzz' as your own");
    await h.press('Done');
    await h.press('Save');
    expect(h.dayLog(today)!.custom, ['zzz']);
    expect(h.data.profiles.single.customSymptoms, ['zzz']);
  });

  for (final (name, lang, theme, size) in [
    ('log-en', Lang.en, ThemePref.light, const Size(360, 1900)),
    ('log-ml-dark', Lang.ml, ThemePref.dark, const Size(360, 1900)),
    ('log-wide', Lang.en, ThemePref.light, const Size(1280, 1900)),
    ('sym-en', Lang.en, ThemePref.light, const Size(360, 1900)),
    ('period-en', Lang.en, ThemePref.light, const Size(360, 1900)),
  ]) {
    testWidgets('picture $name', (tester) async {
      // What main() does before the first frame in Malayalam.
      await tester.runAsync(FullFonts.load);
      final h = await openApp(tester, data: seed(), prefs: Prefs(onboarded: true, checkInAuto: false, lang: lang, theme: theme), size: size);
      if (name == 'period-en') {
        await h.show(showPeriodSheet);
      } else {
        await h.show((c) => showLogSheet(c, today));
        if (name == 'sym-en') await h.press('All symptoms');
      }
      expect(tester.takeException(), isNull);
      await snapshot(tester, '/tmp/u1/new-$name.png');
    });
  }

  testWidgets('no overflow: 320 px, 200% text, Malayalam', (tester) async {
    final data = sample().copyWith(profiles: [profile.copyWith(showIntimacy: true, birthYear: () => 1990)]);
    final h = await openApp(tester, data: data, prefs: const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml), size: const Size(320, 640), textScale: 2);
    await h.show((c) => showLogSheet(c, today));
    expect(tester.takeException(), isNull);
    Navigator.of(h.page, rootNavigator: true).pop();
    await h.settle();
    await h.show((c) => showPeriodSheet(c, period: h.data.periods.first));
    expect(tester.takeException(), isNull);
  });
}
