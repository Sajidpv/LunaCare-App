/// Package U3: the calendar.
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/fonts.dart';
import 'package:lunacare/domain/cycle/chance.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/calendar/calendar_page.dart';
import 'package:lunacare/features/calendar/chance_view.dart';
import 'package:lunacare/features/calendar/month_grid.dart';
import 'package:lunacare/features/calendar/outlook_card.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:lunacare/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const ready = Prefs(onboarded: true, checkInAuto: false);
final seeded = ready.copyWith(activeProfileId: () => 'seed-p');
const night = Prefs(onboarded: true, checkInAuto: false, theme: ThemePref.dark, lang: Lang.ml);

/// The label of a date in the grid begins with the date.
Finder dayOf(String start) => find.bySemanticsLabel(RegExp('^$start(,|\$)'));

void main() {
  test('day chance colours are the CSS ones, light and dark', () {
    const l = LcColors.light, d = LcColors.night;
    const yellow = Color.fromRGBO(245, 190, 0, 0.3);
    const white = Color(0xFFFFFFFF);
    expect(dayPaint(l, level: DayLevel.low).fill, yellow);
    expect(dayPaint(d, level: DayLevel.low).fill, yellow);
    expect(dayPaint(l, level: DayLevel.medium).fill, const Color.fromRGBO(22, 150, 80, 0.2));
    expect(dayPaint(d, level: DayLevel.medium).fill, const Color.fromRGBO(70, 230, 140, 0.2));
    expect(dayPaint(l, level: DayLevel.high).fill, const Color.fromRGBO(22, 150, 80, 0.5));
    expect(dayPaint(l, level: DayLevel.high).ink, l.ink);
    expect(dayPaint(d, level: DayLevel.high).fill, const Color.fromRGBO(70, 230, 140, 0.5));
    expect(dayPaint(d, level: DayLevel.high).ink, white);
    expect(dayPaint(l, level: DayLevel.ovulation).fill, const Color(0xFF14703F));
    expect(dayPaint(l, level: DayLevel.ovulation).ink, white);
    expect(dayPaint(d, level: DayLevel.ovulation).fill, const Color(0xFF5FD394));
    expect(dayPaint(d, level: DayLevel.ovulation).ink, const Color(0xFF062B17));
    // A possible day keeps the level's ground; an expected day takes it in light only.
    expect(dayPaint(l, level: DayLevel.high, possible: true).fill, dayPaint(l, level: DayLevel.high).fill);
    expect(dayPaint(l, level: DayLevel.high, expected: true).fill, l.periodSoft);
    expect(dayPaint(l, level: DayLevel.ovulation, expected: true).ink, white);
    expect(dayPaint(d, level: DayLevel.high, expected: true).fill, dayPaint(d, level: DayLevel.high).fill);
    expect(dayPaint(d, level: DayLevel.low, expected: true).fill, d.periodSoft);
    expect(dayPaint(l, possible: true).fill, l.periodSoft.withValues(alpha: 0.4));
    expect(dayPaint(l, logged: true, isToday: true).inner, l.bg);
    expect(dayPaint(l, logged: true, selected: true).outline, l.onPeriod);
    expect(dayPaint(l, selected: true, breakDay: true).outlineDashed, true);
  });

  testWidgets('the month, its days in words, and the past periods', (tester) async {
    final h = await openApp(tester, location: '/calendar', data: sample(), prefs: ready, size: const Size(360, 2600));
    expect(find.byType(CalendarPage), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Past periods'), findsOneWidget);
    expect(find.text('Check a date'), findsOneWidget);
    expect(find.text('Kochi trip'), findsOneWidget);
    expect(find.text('Tuesday, 22 December'), findsOneWidget);
    expect(find.text('Log this day'), findsOneWidget);
    await h.tap(find.bySemanticsLabel('Next month'));
    expect(find.text('January 2027'), findsOneWidget);
    // The same date, a month on: a coming day offers a plan and no log.
    expect(find.text('Friday, 22 January'), findsOneWidget);
    expect(find.text('Log this day'), findsNothing);
    expect(find.text('Add a plan for this date'), findsOneWidget);
  });

  testWidgets('a period is added for a day, and Undo removes it', (tester) async {
    final h = await openApp(tester, location: '/calendar', data: sample(), prefs: ready, size: const Size(360, 2600));
    final before = h.data.periods.length;
    await h.tap(dayOf('1 December'));
    await h.tap(find.text('Period started this day'));
    expect(h.data.periods.length, before + 1);
    expect(h.data.periods.where((p) => p.start == '2026-12-01'), hasLength(1));
    expect(find.text('Delete this period'), findsOneWidget);
    await h.tap(find.text('Undo'));
    expect(h.data.periods.length, before);
  });

  testWidgets('arrows and Page keys move the chosen date', (tester) async {
    final h = await openApp(tester, location: '/calendar', data: sample(), prefs: ready);
    await h.tap(dayOf('22 December'));
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await h.settle();
    }

    await press(LogicalKeyboardKey.arrowLeft);
    expect(find.text('Monday, 21 December'), findsOneWidget);
    await press(LogicalKeyboardKey.arrowDown);
    expect(find.text('Monday, 28 December'), findsOneWidget);
    await press(LogicalKeyboardKey.pageDown);
    expect(find.text('Thursday, 28 January'), findsOneWidget);
  });

  testWidgets('a swipe turns the month', (tester) async {
    final h = await openApp(tester, location: '/calendar', data: sample(), prefs: ready);
    await tester.drag(find.byType(MonthGrid), const Offset(-200, 0));
    await h.settle();
    expect(find.text('January 2027'), findsOneWidget);
  });

  testWidgets('a plan is added with its answer, and Undo removes it', (tester) async {
    final h = await openApp(tester, location: '/calendar', data: sample(), prefs: ready, size: const Size(360, 2600));
    await h.tap(dayOf('30 December'));
    await h.tap(find.text('Add a plan for this date'));
    expect(find.byType(LcField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Exam');
    await h.settle();
    await h.tap(find.text('Save'));
    expect(h.data.plans.map((p) => p.title), contains('Exam'));
    expect(h.data.plans.last.end, '2026-12-30');
    await h.tap(find.text('Undo'));
    expect(h.data.plans.map((p) => p.title), isNot(contains('Exam')));
  });

  testWidgets('discreet mode shows no chance', (tester) async {
    await openApp(tester, location: '/calendar', data: seed(), prefs: seeded.copyWith(discreet: true), size: const Size(360, 2600));
    expect(find.byType(LevelMark), findsNothing);
    expect(find.textContaining('chance of pregnancy'), findsNothing);
    expect(find.textContaining('Low does not mean safe'), findsNothing);
  });

  testWidgets('pregnancy: appointments, no key of periods, no past periods', (tester) async {
    final data = withProfile((p) => p.copyWith(stage: Stage.pregnant));
    await openApp(tester, location: '/calendar', data: data, prefs: ready, size: const Size(360, 2600));
    expect(find.text('Appointments'), findsOneWidget);
    expect(find.text('Past periods'), findsNothing);
    expect(find.text('Logged'), findsNothing);
  });

  testWidgets('the cards for Today and Cycles draw', (tester) async {
    // Their own pages belong to others; here they only have to lay out.
    final h = await openApp(tester, location: '/about', data: seed(), prefs: seeded);
    final context = tester.element(find.byType(Scrollable).first);
    showDialog<void>(
      context: context,
      builder: (_) => const Material(
        child: SingleChildScrollView(child: Column(children: [TodayChance(), OutlookCard()])),
      ),
    ).ignore();
    await h.settle();
    expect(find.textContaining('Today: '), findsWidgets);
    expect(find.text('Next cycle'), findsOneWidget);
    expect(find.text('Estimated ovulation'), findsOneWidget);
  });

  for (final (name, data) in [('cycling', sample()), ('with levels', seed()), ('pregnant', withProfile((p) => p.copyWith(stage: Stage.pregnant)))]) {
    testWidgets('no overflow at 320 px with 200% text in Malayalam: $name', (tester) async {
      final h = await openApp(
        tester,
        location: '/calendar',
        data: data,
        prefs: name == 'with levels' ? night.copyWith(activeProfileId: () => 'seed-p') : night,
        size: const Size(320, 640),
        textScale: 2,
      );
      await tester.runAsync(FullFonts.load);
      await h.settle();
      for (var i = 0; i < 12; i++) {
        await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -500));
        await tester.pump(const Duration(milliseconds: 300));
      }
      await h.settle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('pictures', (tester) async {
    final dir = const String.fromEnvironment('SHOTS');
    if (dir.isEmpty) return;
    for (final (name, prefs, size) in [
      ('light', ready, const Size(360, 2300)),
      ('dark', ready.copyWith(theme: ThemePref.dark), const Size(360, 2300)),
      ('mldark', night, const Size(360, 2500)),
      ('wide', ready, const Size(1280, 1400)),
    ]) {
      final h = await openApp(
        tester,
        location: '/calendar',
        data: seed(),
        prefs: prefs.copyWith(activeProfileId: () => 'seed-p'),
        size: size,
      );
      await tester.runAsync(FullFonts.load);
      await h.settle();
      await snapshot(tester, '$dir/new_$name.png');
      await tester.pumpWidget(const SizedBox());
      await h.settle();
    }
  });
}
