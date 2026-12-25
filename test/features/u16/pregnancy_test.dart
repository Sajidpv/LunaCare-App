import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/routes.dart';
import 'package:lunacare/app/session.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/data/store.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/weeks/timer_view_model.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:lunacare/ui/icons.g.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/memory_db.dart';
import '../u12/support.dart' show useDevice;

/// Pregnant, [weeks] along on the test day (22 December 2026); null: no dates.
AppData pregnant(int? weeks) => withProfile(
  (p) => p.copyWith(
    stage: Stage.pregnant,
    pregnancy: () => weeks == null ? null : PregnancyInfo(basis: PregnancyBasis.lmp, date: addDays('2026-12-22', -7 * weeks), startedOn: '2026-12-01'),
  ),
);

final en = Strings.of(Lang.en);
Finder button(String text) => find.widgetWithText(LcButton, text);

void main() {
  group('checks', () {
    testWidgets('windows, adding a date with Undo, calendar file and birth plan', (tester) async {
      final device = useDevice();
      final h = await openApp(tester, location: Routes.weeksChecks, data: pregnant(20), size: const Size(360, 900));
      expect(find.text(en.t('pg.checksFirst')), findsOneWidget);
      for (var n = 1; n <= 4; n++) {
        expect(find.text(en.t('pg.v$n')), findsOneWidget);
      }
      // The first window has gone by with no date.
      expect(find.text(en.t('pg.canGo')), findsOneWidget);
      expect(button(en.t('pg.toCalendar')), findsNothing);

      await h.tap(button(en.t('pg.addDate')).at(1));
      expect(tester.widget<LcButton>(button(en.t('action.save'))).onTap, isNull);
      await h.tap(find.text('dd/mm/yyyy'));
      await h.tap(find.text('OK'));
      await h.tap(button(en.t('action.save')));
      final plan = h.data.plans.singleWhere((p) => p.slot == PlanSlot.v2);
      // The date picker opens at the machine's own today.
      final picked = todayLocal();
      expect((plan.start, plan.end, plan.kind, plan.title), (picked, picked, PlanKind.appointment, en.t('pg.visitTitle', {'n': 2})));
      expect(find.text(en.t('today.noted')), findsOneWidget);

      await h.tap(find.text(en.t('pg.done')));
      expect(h.data.plans.singleWhere((p) => p.id == plan.id).done, isTrue);
      await h.tap(button(en.t('pg.toCalendar')));
      expect(device.saved.single.name, 'lunacare-reminders.ics');
      expect(device.saved.single.text, contains('UID:plan-${plan.id}@thinkal'));

      await h.tap(find.text(en.t('pg.b.blood')));
      expect(h.data.profiles.single.birthPlan, ['blood']);
      await h.tap(find.text(en.t('pg.b.blood')));
      expect(h.data.profiles.single.birthPlan, isEmpty);
    });

    testWidgets('without dates there are no windows but a date can be added', (tester) async {
      await openApp(tester, location: Routes.weeksChecks, data: pregnant(null));
      expect(find.text(en.t('pg.canGo')), findsNothing);
      expect(button(en.t('pg.addDate')), findsNWidgets(4));
    });
  });

  group('moves', () {
    testWidgets('each tap is saved at once; finishing keeps the note', (tester) async {
      final h = await openApp(tester, location: Routes.weeksMoves, data: pregnant(30), size: const Size(360, 900));
      await h.tap(button(en.t('pg.startCount')));
      await h.tap(button(en.t('pg.yes')));
      expect(tester.widget<LcButton>(button(en.t('pg.undo'))).onTap, isNull);
      await h.tap(button(en.t('pg.felt')));
      expect(h.data.movements.single.taps, 1);
      await h.tap(button(en.t('pg.felt')));
      await h.tap(button(en.t('pg.undo')));
      expect(h.data.movements.single.taps, 1);
      await h.tap(button(en.t('pg.undo')));
      expect(h.data.movements, isEmpty);
      await h.tap(button(en.t('pg.felt')));
      await h.tap(button(en.t('pg.finish')));
      expect(find.text(en.t('pg.saved')), findsOneWidget);
      await tester.enterText(find.byType(TextField), ' quiet ');
      await h.settle();
      await h.tap(button(en.t('pg.saveNote')));
      expect(h.data.movements.single.note, 'quiet');
      expect(find.text(en.t('pg.history')), findsOneWidget);
      expect(find.textContaining('quiet'), findsOneWidget);
    });

    testWidgets('"less than usual", "no" and finishing with none all say to contact', (tester) async {
      final h = await openApp(tester, location: Routes.weeksMoves, data: pregnant(30), size: const Size(360, 900));
      Future<void> contacts() async {
        expect(find.text(en.t('pg.contactNow')), findsOneWidget);
        expect(button(en.t('pg.call108')), findsOneWidget);
        await h.tap(button(en.t('pg.back')));
      }

      await h.tap(find.text(en.t('pg.less')));
      await contacts();
      await h.tap(button(en.t('pg.startCount')));
      await h.tap(button(en.t('pg.no')));
      await contacts();
      await h.tap(button(en.t('pg.startCount')));
      await h.tap(button(en.t('pg.yes')));
      await h.tap(button(en.t('pg.finish')));
      await contacts();
      expect(h.data.movements, isEmpty);
    });

    testWidgets('early in pregnancy there is nothing to count', (tester) async {
      await openApp(tester, location: Routes.weeksMoves, data: pregnant(10));
      expect(find.text(en.t('pg.movesEarly')), findsOneWidget);
      expect(find.text(en.t('pg.less')), findsNothing);
    });
  });

  group('timer', () {
    testWidgets('before term it is behind a gate; then start, stop, undo, delete, new', (tester) async {
      final h = await openApp(tester, location: Routes.weeksTimer, data: pregnant(30), size: const Size(360, 900));
      expect(find.text(en.t('pg.gate')), findsOneWidget);
      expect(button(en.t('pg.tStart')), findsNothing);
      await h.tap(button(en.t('pg.gateOpen')));
      // The warning stays, whatever the times show.
      expect(find.text(en.t('pg.gate')), findsOneWidget);
      await h.tap(button(en.t('pg.tStart')));
      expect(h.data.tightenings.single.rows.single.e, isNull);
      await h.tap(button(en.t('pg.tStop')));
      expect(h.data.tightenings.single.rows.single.e, isNotNull);
      await h.tap(button(en.t('pg.undo')));
      expect(h.data.tightenings.single.rows.single.e, isNull);
      await h.tap(button(en.t('pg.tStop')));
      await h.tap(button(en.t('pg.tNew')));
      expect(h.data.tightenings, hasLength(2));
      expect(find.byWidgetPredicate((w) => w is LcButton && w.icon == LcIcons.x), findsNothing);
      await h.tap(button(en.t('pg.tStart')));
      await h.tap(button(en.t('pg.tStop')));
      await h.tap(find.byWidgetPredicate((w) => w is LcButton && w.icon == LcIcons.x));
      expect(h.data.tightenings.expand((r) => r.rows), hasLength(1));
    });
  });

  testWidgets('a long one raises the alert, which stays after it is taken back', (tester) async {
    var now = 1000000;
    late LunaStore store;
    await tester.runAsync(() async {
      store = LunaStore(db: fileDb(tempDbPath()), iterations: 10);
      await store.open();
      await store.commit(putAll(pregnant(38)));
      await store.setPrefs((p) => p.copyWith(onboarded: true));
    });
    final session = SessionCubit(store, now: () => testNow);
    final vm = TimerViewModel(session, store, now: () => now);
    Future<void> settle() => tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    expect((vm.state.gated, vm.state.alert, vm.state.on), (false, null, false));
    vm.tap();
    await settle();
    now += 125000;
    vm.tick();
    await settle();
    expect(vm.state.elapsed, '2:05');
    expect(vm.state.alert?.name, 'long');
    expect(store.state.data.tightenings.single.alert, RunAlert.long);
    vm.undo();
    await settle();
    expect(vm.state.rows, isEmpty);
    expect(vm.state.alert?.name, 'long');
    await tester.runAsync(() async {
      await vm.close();
      await session.close();
      store.close();
    });
  });

  testWidgets('fit 320 px at 200% in Malayalam', (tester) async {
    for (final route in [Routes.weeksChecks, Routes.weeksMoves, Routes.weeksTimer]) {
      await openApp(
        tester,
        location: route,
        data: pregnant(39),
        prefs: const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml),
        size: const Size(320, 640),
        textScale: 2,
      );
      expect(tester.takeException(), isNull, reason: route);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('discreet mode shows the neutral pinned card', (tester) async {
    for (final route in [Routes.weeksChecks, Routes.weeksMoves, Routes.weeksTimer]) {
      await openApp(tester, location: route, data: pregnant(30), prefs: const Prefs(onboarded: true, checkInAuto: false, discreet: true));
      expect(find.text(Strings.of(Lang.en, discreet: true).t('pg.pinnedDiscreet')), findsOneWidget, reason: route);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
