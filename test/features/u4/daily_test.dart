/// Package U4: today's list, the daily list page and the check-in.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/today/cards/check_in_card.dart';
import 'package:lunacare/features/today/cards/today_list.dart';
import 'package:lunacare/features/today/quick_sheet.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const ready = Prefs(onboarded: true, checkInAuto: false);
const tall = Size(360, 4000);

/// A recent period, so that no notice stands in the way of the check-in.
/// With a birth year: the card that asks for one has its own Save and Not now.
AppData recent() => sample().copyWith(profiles: [profile.copyWith(birthYear: () => 1995)], periods: cycles('2026-10-20', [28, 29]), logs: const []);

Finder label(String text) => find.bySemanticsLabel(text);
Finder chip(String text) => find.widgetWithText(LcChip, text);
Finder button(String text) => find.widgetWithText(LcButton, text);
final sheet = find.byType(CheckInBody);
Finder inSheet(Finder f) => find.descendant(of: sheet, matching: f);

void main() {
  testWidgets('today: the rows, a + with its message, Edit and Undo, a tick box', (tester) async {
    final h = await openApp(tester, data: recent(), prefs: ready, size: tall);
    expect(find.byType(TodayList), findsOneWidget);
    expect(find.text("Today's list"), findsOneWidget);
    // Five rows, the rest behind Show all.
    expect(find.text('Self-care'), findsNothing);
    await h.tap(button('Show all'));
    expect(find.text('Self-care'), findsOneWidget);
    expect(find.text('Iron tablet'), findsOneWidget);

    await h.tap(label('Add Water now'));
    await h.tap(label('Add Water now'));
    expect(h.data.ticks, hasLength(2));
    expect(find.textContaining('2 times, '), findsOneWidget);
    await h.tap(button('Undo'));
    expect(h.data.ticks, hasLength(1));

    await h.tap(label('Add Meal now'));
    await h.tap(button('Edit'));
    expect(find.text('Edit Meal'), findsOneWidget);
    await h.tap(chip('Lunch'));
    await h.tap(button('Save'));
    expect(h.data.ticks.where((t) => t.meal == MealId.lunch), hasLength(1));
    expect(find.textContaining(', Lunch'), findsOneWidget);

    await h.tap(label('Mark Sleep done'));
    expect(h.data.ticks, hasLength(3));
    await h.tap(label('Mark Sleep done'));
    expect(h.data.ticks, hasLength(2));
  });

  testWidgets('a dose is marked, edited and cleared', (tester) async {
    final h = await openApp(tester, data: recent(), prefs: ready, size: tall);
    await h.tap(button('Show all'));
    await h.tap(label('Mark Iron tablet done'));
    expect(h.data.logs.single.doses.single.itemId, 'i1');
    await h.tap(label('Mark Iron tablet done'));
    expect(h.data.logs, isEmpty);
  });

  testWidgets('the entry sheet refuses a later day, saves a note and deletes', (tester) async {
    final data = recent().copyWith(
      routines: const [RoutineItem(id: 'r1', profileId: 'p1', order: 0, kind: RoutineKind.exercise, repeat: true, show: RoutineShow.daily)],
      ticks: const [RoutineTick(id: 't1', profileId: 'p1', itemId: 'r1', date: '2026-12-22', time: '00:00')],
    );
    final h = await openApp(tester, data: data, prefs: ready, size: tall);
    await h.tap(find.text('12:00 am'));
    expect(find.text('Edit Exercise'), findsOneWidget);
    await tester.enterText(find.widgetWithText(LcField, 'Minutes'), '30');
    await tester.enterText(find.widgetWithText(LcField, 'What did you do?'), 'Walk');
    await h.settle();
    await h.tap(button('Save'));
    expect(h.data.ticks.single.minutes, 30);
    expect(h.data.ticks.single.note, 'Walk');
    await h.tap(find.text('12:00 am'));
    await h.tap(button('Delete'));
    expect(h.data.ticks, isEmpty);
  });

  testWidgets('a time still to come is refused', (tester) async {
    final data = recent().copyWith(
      routines: const [RoutineItem(id: 'r1', profileId: 'p1', order: 0, kind: RoutineKind.sleep, repeat: false, show: RoutineShow.daily)],
      // Later than the real clock the app reads, except in the last minute of a day.
      ticks: const [RoutineTick(id: 't1', profileId: 'p1', itemId: 'r1', date: '2026-12-22', time: '23:59')],
    );
    final h = await openApp(tester, data: data, prefs: ready, size: tall);
    await h.tap(find.text('11:59 pm'));
    await h.tap(button('Save'));
    expect(find.text('That time is in the future.'), findsOneWidget);
    expect(button('Save'), findsOneWidget);
  });

  testWidgets('history of an item', (tester) async {
    final data = recent().copyWith(
      routines: const [RoutineItem(id: 'r1', profileId: 'p1', order: 0, kind: RoutineKind.water, repeat: true, show: RoutineShow.daily)],
      ticks: [
        for (final (i, time) in ['08:00', '10:00', '12:00', '14:00', '16:00'].indexed)
          RoutineTick(id: 't$i', profileId: 'p1', itemId: 'r1', date: i < 3 ? '2026-12-21' : '2026-12-01', time: time),
      ],
    );
    final h = await openApp(tester, location: '/daily', data: data, prefs: ready, size: tall);
    expect(find.text('Daily list'), findsOneWidget);
    expect(find.text('Mon, 21 December'), findsOneWidget);
    expect(find.text('Tue, 1 December'), findsNothing);
    expect(find.textContaining('Usually between'), findsNothing);
    await h.tap(chip('Last 30 days'));
    expect(find.text('Tue, 1 December'), findsOneWidget);
    expect(find.textContaining('Usually between'), findsOneWidget);
  });

  testWidgets('the list is arranged, added to, removed from and restored', (tester) async {
    final h = await openApp(tester, location: '/daily?view=edit', data: recent(), prefs: ready, size: tall);
    List<String> order() => [
      for (final r in [...h.data.routines]..sort((a, b) => a.order - b.order)) r.kind.name,
    ];
    expect(order().take(2), ['water', 'meal']);
    await h.tap(label('Move Water down'));
    expect(order().take(2), ['meal', 'water']);

    await h.tap(button('Add your own item'));
    await tester.enterText(find.widgetWithText(LcField, 'Name'), 'Yoga');
    await h.settle();
    await h.tap(chip('Chosen days'));
    expect(tester.widget<LcButton>(button('Save')).onTap, isNull);
    await h.tap(chip('Mon'));
    await h.tap(button('Save'));
    final yoga = h.data.routines.singleWhere((r) => r.name == 'Yoga');
    expect(yoga.show.days, [1]);

    await h.tap(find.text('Yoga'));
    await h.tap(button('Remove from list'));
    expect(h.data.routines.singleWhere((r) => r.id == yoga.id).archived, isTrue);
    await h.tap(button('Add back Yoga'));
    expect(h.data.routines.singleWhere((r) => r.id == yoga.id).archived, isFalse);

    // A built-in saved untouched keeps following the language.
    await h.tap(find.text('Meal'));
    await h.tap(button('Save'));
    expect(h.data.routines.singleWhere((r) => r.kind == RoutineKind.meal).name, isNull);
  });

  testWidgets('the preset adds only what she ticks, and is offered once', (tester) async {
    final h = await openApp(tester, data: recent(), prefs: ready, size: tall);
    await h.tap(button('Period-day items'));
    expect(find.text('Already in your list'), findsNWidgets(4));
    await h.tap(find.text('Warm compress'));
    await h.tap(button('Add'));
    final added = h.data.routines.singleWhere((r) => r.name == 'Warm compress');
    expect((added.show, added.repeat), (RoutineShow.period, true));
    expect(h.data.profiles.single.daily!.presetOffered, isTrue);
    expect(find.text('Add a few items that show on period days?'), findsNothing);
  });

  testWidgets('closing the preset also counts as asked', (tester) async {
    final h = await openApp(tester, data: recent(), prefs: ready, size: tall);
    await h.tap(button('Period-day items'));
    await h.tap(find.byWidgetPredicate((w) => w is LcButton && w.label == 'Close'));
    expect(h.data.profiles.single.daily!.presetOffered, isTrue);
    expect(h.data.routines, hasLength(7));
  });

  testWidgets('the check-in opens by itself once, and can be turned off', (tester) async {
    final h = await openApp(tester, data: recent(), prefs: const Prefs(onboarded: true), size: tall);
    expect(sheet, findsOneWidget);
    expect(h.data.profiles.single.dismissed['checkin'], '2026-12-22');
    expect(button('Not now'), findsOneWidget);
    await h.tap(button("Don't ask again"));
    expect(sheet, findsNothing);
    expect(h.store.state.prefs.checkInAuto, isFalse);
  });

  testWidgets('from the card: choices are saved and counted, More opens the day', (tester) async {
    final h = await openApp(tester, data: recent(), prefs: ready, size: tall);
    expect(sheet, findsNothing);
    await h.tap(find.textContaining('Check in: '));
    expect(find.text('How is today?'), findsWidgets);
    expect(button('Done'), findsOneWidget);
    expect(inSheet(find.textContaining('Saved.')), findsNothing);
    await h.tap(inSheet(find.text('Calm')));
    expect(h.data.logs, hasLength(1));
    expect(inSheet(find.textContaining('Saved.')), findsOneWidget);
    await h.tap(inSheet(button('More')));
    expect(sheet, findsNothing);
    expect(find.text('Questions to ask the doctor'), findsOneWidget);
  });

  testWidgets('the + of the navigation opens the same sheet', (tester) async {
    final h = await openApp(tester, location: '/kit', data: recent(), prefs: ready);
    await h.tap(find.text('Check in'));
    expect(find.byType(QuickSheetBody), findsOneWidget);
    await h.tap(inSheet(button('More')));
    expect(find.byType(QuickSheetBody), findsNothing);
    expect(find.text('Questions to ask the doctor'), findsOneWidget);
  });

  testWidgets('a flow asks about a period', (tester) async {
    final h = await openApp(tester, data: recent(), prefs: ready, size: tall);
    await h.tap(find.textContaining('Check in: '));
    await h.tap(inSheet(chip('Medium')));
    expect(find.text('Did a period start on this day?'), findsOneWidget);
  });

  test('when the check-in may open by itself', () {
    const prefs = Prefs(onboarded: true);
    final data = recent();
    bool may({AppData? d, Prefs p = prefs, Profile? who, String today = '2026-12-22'}) => mayOfferCheckIn(d ?? data, p, who ?? profile, today, '10:40');
    expect(may(), isTrue);
    expect(may(p: const Prefs(onboarded: true, checkInAuto: false)), isFalse);
    expect(may(p: const Prefs(onboarded: true, discreet: true)), isFalse);
    expect(may(who: profile.copyWith(dismissed: {'checkin': '2026-12-22'})), isFalse);
    expect(may(who: profile.copyWith(dismissed: {'checkin': '2026-12-21'})), isTrue);
    expect(may(who: profile.copyWith(createdAt: '2026-12-22T09:00:00.000Z')), isFalse);
    expect(may(d: data.copyWith(logs: [log('2026-12-22')])), isFalse);
    // Long overdue: the notice about it must not be covered.
    expect(may(d: recent().copyWith(periods: cycles('2026-05-01', [28, 29]))), isFalse);
  });

  for (final lang in Lang.values) {
    testWidgets('fits 320 px at 200% text, ${lang.name}', (tester) async {
      final prefs = Prefs(onboarded: true, checkInAuto: false, lang: lang);
      final data = recent().copyWith(
        routines: const [RoutineItem(id: 'r1', profileId: 'p1', order: 0, kind: RoutineKind.water, repeat: true, show: RoutineShow.daily)],
        ticks: const [RoutineTick(id: 't1', profileId: 'p1', itemId: 'r1', date: '2026-12-22', time: '00:00')],
      );
      final h = await openApp(tester, location: '/daily', data: data, prefs: prefs, size: const Size(320, 700), textScale: 2);
      expect(tester.takeException(), isNull);
      await h.tap(find.byType(LcChip).at(1));
      expect(tester.takeException(), isNull);
      await h.tap(find.byType(LcButton).hitTestable().last);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the check-in fits 320 px at 200% text in Malayalam', (tester) async {
    await openApp(
      tester,
      data: recent(),
      prefs: const Prefs(onboarded: true, lang: Lang.ml),
      size: const Size(320, 700),
      textScale: 2,
    );
    expect(sheet, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
