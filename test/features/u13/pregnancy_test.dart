/// Package U13: pregnancy on Today, the week, labour and food pages, stopping, and settings.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/fonts.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/ops.dart';
import 'package:lunacare/features/today/cards/pregnancy_home.dart';
import 'package:lunacare/features/weeks/common.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const ready = Prefs(onboarded: true, checkInAuto: false);

/// Week 23, day 0 on 2026-12-22.
const lmp = PregnancyInfo(basis: PregnancyBasis.lmp, date: '2026-07-14', startedOn: '2026-08-20');

Profile pregnant([String? date = '2026-07-14', PregView? view]) => profile.copyWith(
  stage: Stage.pregnant,
  pregnancy: date == null ? null : () => PregnancyInfo(basis: PregnancyBasis.lmp, date: date, startedOn: '2026-08-20'),
  pregView: () => view,
);

const temple = Plan(id: 'a1', profileId: 'p1', title: 'Scan', start: '2027-01-03', end: '2027-01-03', kind: PlanKind.appointment);
const hospital = Contact(id: 'c1', profileId: 'p1', role: ContactRole.hospital, name: 'City Hospital', phone: '0484 123456');

AppData having(Profile p) => sample().copyWith(profiles: [p], periods: const [], plans: [temple], contacts: [hospital]);

extension on Harness {
  Future<void> press(String text) => tap(find.text(text).last);
  Profile get me => data.profiles.single;
}

/// The words of this part of the app, not of parts others are porting.
Finder inHome(Finder f) => find.descendant(of: find.byType(PregnancyHome), matching: f);

void main() {
  testWidgets('Today: the week, the baby, the appointments and the pages for this week', (tester) async {
    final h = await openApp(tester, data: having(pregnant()), size: const Size(360, 3000));
    expect(find.text('Week 23, day 0'), findsOneWidget);
    expect(find.text('Estimated due date: 20 April 2027'), findsOneWidget);
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Scan'), findsWidgets);
    expect(inHome(find.text('Movements')), findsOneWidget);
    expect(inHome(find.text('Tightenings timer')), findsOneWidget);
    await h.press('This week');
    expect(find.text('Week by week'), findsOneWidget);
  });

  testWidgets('Today before 16 weeks: no movements, and the timer is the danger signs', (tester) async {
    final h = await openApp(tester, data: having(pregnant('2026-10-20')), size: const Size(360, 3000));
    expect(inHome(find.text('Movements')), findsNothing);
    expect(inHome(find.text('Tightenings timer')), findsNothing);
    await h.press('Tightenings or pain before 20 weeks');
    expect(find.text('Go to hospital now, day or night'), findsOneWidget);
    expect(find.text('Call 108 (ambulance)'), findsOneWidget);
    expect(find.text('Call City Hospital'), findsOneWidget);
  });

  testWidgets('Today past 41 and 42 weeks says to contact the hospital', (tester) async {
    await openApp(tester, data: having(pregnant('2026-03-01')), size: const Size(360, 3000));
    expect(find.textContaining('After 41 weeks'), findsOneWidget);
    expect(find.text('Past 42 weeks: contact your hospital.'), findsOneWidget);
  });

  testWidgets('without dates they are asked for, and saved with Undo', (tester) async {
    final h = await openApp(tester, data: having(pregnant(null)), size: const Size(360, 3000));
    expect(find.text('Add your dates to see the week.'), findsOneWidget);
    await h.press('Save');
    expect(h.me.pregnancy, isNull, reason: 'no date yet');
    await h.tap(inHome(find.text('dd/mm/yyyy')));
    await h.press('1');
    await h.press('OK');
    await h.press('Save');
    expect(h.me.pregnancy?.date, '2026-12-01');
    expect(find.text('Week 3, day 0'), findsOneWidget);
    await h.press('Undo');
    expect(h.me.pregnancy, isNull);
  });

  testWidgets('discreet mode: no bar, no card, no warning, neutral pinned words', (tester) async {
    await openApp(tester, data: having(pregnant()), prefs: ready.copyWith(discreet: true), size: const Size(360, 3000));
    expect(find.text('This week'), findsNothing);
    expect(find.textContaining('contact your doctor or hospital now'), findsNothing);
    expect(find.text('Something feels wrong or different? Get help now'), findsOneWidget);
  });

  testWidgets('baby pages off: the week can be hidden too', (tester) async {
    final h = await openApp(tester, data: having(pregnant('2026-07-14', const PregView(baby: false))), size: const Size(360, 3000));
    expect(inHome(find.text('Week by week')), findsNothing);
    await h.press('Hide the week');
    expect(h.me.pregView?.week, isFalse);
    expect(find.text('Week 23, day 0'), findsNothing);
  });

  testWidgets('week by week turns the pages within 3 and 41, and can be hidden', (tester) async {
    final h = await openApp(tester, location: '/weeks', data: having(pregnant('2026-11-24')), size: const Size(360, 1400));
    expect(find.text('Week 4'), findsOneWidget);
    await h.press('Earlier');
    expect(find.text('Weeks 0 to 3'), findsOneWidget);
    await h.press('Earlier');
    expect(find.text('Weeks 0 to 3'), findsOneWidget);
    await h.press('Later');
    expect(find.text('Week 4'), findsOneWidget);
    for (var i = 0; i < 37; i++) {
      await h.tap(find.text('Later'));
    }
    expect(find.text('Week 41 and after'), findsOneWidget);
    await h.press('Hide these pages');
    expect(h.me.pregView?.baby, isFalse);
    expect(find.text('These pages are hidden.'), findsOneWidget);
  });

  testWidgets('another stage gets the line and nothing of the page', (tester) async {
    for (final path in ['/weeks', '/weeks/food', '/weeks/labour']) {
      await openApp(tester, location: path, data: sample());
      expect(find.text('This page is for pregnancy mode'), findsWidgets);
      expect(find.byType(WhenToCall), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('food ideas follow the week, and can be off', (tester) async {
    final h = await openApp(tester, location: '/weeks/food', data: having(pregnant()), size: const Size(360, 3000));
    // Week 23: the third of the seven days.
    expect(find.text('Matta rice, parippu, cheera thoran, curd.'), findsOneWidget);
    await tester.runAsync(() => h.store.commit(putAll(having(pregnant('2026-07-14', const PregView(food: false))))));
    await h.settle();
    expect(find.text('Food'), findsNothing);
    expect(find.text('Moving'), findsOneWidget);
  });

  testWidgets('stopping offers to remove appointments, with Undo', (tester) async {
    final h = await openApp(tester, data: having(pregnant()), size: const Size(360, 3000));
    await h.press('Stop pregnancy mode');
    expect(h.me.stage, Stage.cycling);
    expect(find.text('Remove upcoming pregnancy appointments?'), findsOneWidget);
    await h.press('Remove the ticked ones');
    expect(h.data.plans, hasLength(1), reason: 'none ticked');
    await h.tap(find.textContaining('Scan, '));
    await h.press('Remove the ticked ones');
    expect(h.data.plans, isEmpty);
    expect(find.text('Deleted.'), findsOneWidget);
    await h.press('Undo');
    expect(h.data.plans, hasLength(1));
  });

  testWidgets('"If this pregnancy has ended" takes the place of the sheet', (tester) async {
    final h = await openApp(tester, data: having(pregnant()), size: const Size(360, 3000));
    await h.press('Stop pregnancy mode');
    await h.press('If this pregnancy has ended');
    expect(find.text('Remove upcoming pregnancy appointments?'), findsNothing);
    expect(find.text('Call 112 (emergency)'), findsOneWidget);
  });

  testWidgets('settings: the switches, and deleting the notes with Undo', (tester) async {
    final data = having(pregnant()).copyWith(
      movements: const [MovementNote(id: 'm1', profileId: 'p1', date: '2026-12-20', time: '09:00', minutes: 20, taps: 10)],
    );
    final h = await openApp(tester, location: '/settings#pregnancy', data: data, size: const Size(360, 1200));
    for (final label in ['Show weekly baby pages', 'Show sizes', 'Show food ideas', 'Show the week on Today']) {
      await h.press(label);
    }
    expect(h.me.pregView, const PregView(baby: false, sizes: false, food: false, week: false));
    await h.press('Delete pregnancy notes');
    await h.press('Delete');
    expect(h.data.movements, isEmpty);
    await h.press('Undo');
    expect(h.data.movements, hasLength(1));
  });

  for (final path in ['/', '/weeks', '/weeks/food', '/weeks/labour', '/settings#pregnancy']) {
    testWidgets('$path fits 320 px at 200% text in Malayalam', (tester) async {
      await tester.runAsync(FullFonts.load);
      await openApp(
        tester,
        location: path,
        data: having(pregnant()),
        prefs: ready.copyWith(lang: Lang.ml),
        size: const Size(320, 9000),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
