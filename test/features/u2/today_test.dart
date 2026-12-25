/// Package U2: Today, the ring and the Weave.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/session.dart';
import 'package:lunacare/core/fonts.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/today/cards/cycle_home.dart';
import 'package:lunacare/features/today/cards/cycle_ring.dart';
import 'package:lunacare/features/today/cards/first_period_card.dart';
import 'package:lunacare/features/today/cards/pregnancy_home.dart';
import 'package:lunacare/features/today/cards/trackers.dart';
import 'package:lunacare/features/today/cards/weave.dart';
import 'package:lunacare/features/today/today_view_model.dart';
import 'package:material_ui/material_ui.dart' hide Flow;

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const today = '2026-12-22';
const ready = Prefs(onboarded: true, checkInAuto: false);

extension on Harness {
  Future<void> press(String text) => tap(find.text(text).last);
  List<Period> get periods => data.periods.where((p) => p.profileId == 'p1').toList()..sort((a, b) => a.start.compareTo(b.start));
  DayLog? dayLog(String date) => data.logs.where((l) => l.date == date).firstOrNull;
}

/// Sample data with these periods and nothing else changed.
AppData having(List<Period> periods, [Profile p = profile]) => sample().copyWith(profiles: [p], periods: periods);

void main() {
  testWidgets('the estimate, the ring, and a period started today, with Undo', (tester) async {
    final h = await openApp(tester, data: sample());
    // Last start 2026-10-27: late by the end of December.
    expect(find.textContaining('days later than expected'), findsOneWidget);
    expect(find.byType(CycleRing), findsOneWidget);
    expect(find.text('Your cycles'), findsOneWidget);
    await h.press('Period started today');
    expect(h.periods.last.start, today);
    expect(find.text('Period, day 1'), findsOneWidget);
    await h.press('Undo');
    expect(h.periods.last.start, isNot(today));
  });

  testWidgets('ending, marking as ending today, and still bleeding', (tester) async {
    final h = await openApp(tester, data: having([period('2026-12-20', null)]));
    expect(find.text('Period, day 3'), findsOneWidget);
    await h.press('Period ended today');
    expect(h.periods.single.end, today);
    expect(find.text('Your period is marked as ending today.'), findsOneWidget);
    await h.press('Still bleeding');
    expect(h.periods.single.end, isNull);
    expect(h.periods.single.bleedThrough, today);
  });

  testWidgets('a period left open asks for its end, within 30 days of bleeding', (tester) async {
    final h = await openApp(tester, data: having([period('2026-12-01', null)]));
    expect(find.text('Has your period ended?'), findsOneWidget);
    await h.press('Yes, it ended on…');
    // The sheet's button: the card that asks for a birth date has a Save too.
    final save = find.text('Save').last;
    await h.tap(save);
    expect(h.periods.single.end, isNull, reason: 'no date yet');
    await h.tap(find.text('dd/mm/yyyy'));
    await h.press('5');
    await h.press('OK');
    await h.press('Save');
    expect(h.periods.single.end, '2026-12-05');
  });

  testWidgets('estimate details open on a tap', (tester) async {
    final h = await openApp(tester, data: having(cycles('2026-10-12', [28, 28])));
    expect(find.textContaining('Next period around'), findsOneWidget);
    expect(find.textContaining('Usually lasts'), findsNothing);
    await h.press('Estimate details');
    expect(find.text('Usually lasts about 5 days.'), findsOneWidget);
  });

  testWidgets('quick log writes flow, pain and mood', (tester) async {
    final h = await openApp(tester, data: sample());
    await h.press('Pain');
    await h.press('Mild');
    expect(h.dayLog(today)?.pain, 1);
    await h.press('Mood');
    await h.press('Calm');
    expect(h.dayLog(today)?.moods, [MoodId.calm]);
    // The chip, not the label over the faces.
    await h.tap(find.text('Mood').first);
    expect(find.text('Calm'), findsNothing);
  });

  testWidgets('tapping the block above the buttons opens the calendar', (tester) async {
    final h = await openApp(tester, data: sample());
    await h.tap(find.byType(CycleRing));
    expect(find.byType(CycleHome), findsNothing);
  });

  testWidgets('each stage has its own page', (tester) async {
    await openApp(tester, data: withProfile((p) => p.copyWith(stage: Stage.pregnant)));
    expect(find.byType(PregnancyHome), findsOneWidget);
    expect(find.byType(CycleHome), findsNothing);
  });

  testWidgets('before the first period: its card, the trackers once, and facts in turn', (tester) async {
    final h = await openApp(
      tester,
      data: having(const [], profile.copyWith(stage: Stage.firstPeriods)),
      size: const Size(360, 2000),
    );
    expect(find.byType(FirstPeriodCard), findsOneWidget);
    expect(find.byType(Trackers), findsOneWidget);
    final fact = find.text('Good to know');
    expect(fact, findsOneWidget);
    String shown() => tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join('|');
    final before = shown();
    await h.press('Another fact');
    expect(shown(), isNot(before));
  });

  testWidgets('no estimate, no ring; a screen reader is told the Weave', (tester) async {
    await openApp(tester, data: having(const []));
    expect(find.text('Add your last period to see an estimate.'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Day ')), findsNothing);
    expect(find.byType(Weave), findsOneWidget);
  });

  testWidgets('the ring and the Weave say what they show', (tester) async {
    final handle = tester.ensureSemantics();
    await openApp(
      tester,
      data: seed(),
      prefs: ready.copyWith(activeProfileId: () => 'seed-p'),
      size: const Size(360, 2000),
    );
    expect(find.bySemanticsLabel('Day 18 of a cycle estimated at about 28 days.'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Lengths of recent cycles in days: 31, 28, 28\. Today is day 18')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('discreet mode leaves out the blossom', (tester) async {
    await openApp(tester, data: sample(), prefs: ready.copyWith(discreet: true));
    expect(find.byWidgetPredicate((w) => w.runtimeType.toString() == 'Blossom'), findsNothing);
  });

  test('the ring and the Weave of the invented year', () {
    final data = seed();
    final s = AppSession(data: data, prefs: ready, profile: data.profiles.single, today: today);
    final ring = ringOf(s)!;
    expect((ring.day, ring.length, ring.bled, ring.late), (18, 28, 5, 0));
    final weave = weaveOf(s, 3)!;
    expect([for (final r in weave.rows) r.length], [31, 28, 28, null]);
    expect(weave.rows.last.today, 17);
    expect(weave.columns, inInclusiveRange(28, 45));
  });

  for (final reduce in [false, true]) {
    testWidgets('no overflow at 320 px, 200% text, Malayalam${reduce ? ', reduce motion' : ''}', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: reduce);
      await tester.runAsync(FullFonts.load);
      final h = await openApp(
        tester,
        data: sample(),
        prefs: ready.copyWith(lang: Lang.ml),
        size: const Size(320, 6000),
        textScale: 2,
      );
      await h.settle();
      expect(tester.takeException(), isNull);
    });
  }
}
