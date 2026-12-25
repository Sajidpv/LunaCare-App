import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/settings/views/reminders.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';
import 'support.dart';

final export = find.widgetWithText(LcButton, 'Download calendar file');

AppData withRoutines() => sample().copyWith(
  routines: const [
    RoutineItem(id: 'r2', profileId: 'p1', order: 1, kind: RoutineKind.rest, repeat: true, show: RoutineShow.daily),
    RoutineItem(id: 'r1', profileId: 'p1', order: 0, kind: RoutineKind.water, repeat: true, show: RoutineShow.daily),
    RoutineItem(id: 'r3', profileId: 'p1', order: 2, kind: RoutineKind.meal, repeat: true, show: RoutineShow.daily),
  ],
);

void main() {
  testWidgets('nothing chosen says so; chosen things go into one file', (tester) async {
    final device = useDevice();
    final h = await openView(tester, const RemindersView(), data: withRoutines(), size: const Size(360, 1800));
    await h.tap(export);
    expect(find.text('Choose something to add first.'), findsOneWidget);
    expect(device.saved, isEmpty);

    await h.tap(find.text('Expected period, with an alarm 2 days before'));
    await h.tap(find.text('Medicine times, every day'));
    await h.tap(find.text('Plans and appointments'));
    await h.tap(export);
    final file = device.saved.single;
    expect(file.name, 'lunacare-reminders.ics');
    expect(file.type, 'text/calendar');
    expect(file.text, contains('UID:expected-p1@thinkal'));
    expect(file.text, contains('UID:med-i1-0900@thinkal'));
    expect(file.text, contains('UID:plan-pl1@thinkal'));
    expect(file.text, contains('SUMMARY:LunaCare reminder'));
    expect(file.text, isNot(contains('Iron')));
    expect(find.text('Calendar file saved. Open it to add the reminders.'), findsOneWidget);
  });

  testWidgets('list items in her order, without meals; only those with a time are added', (tester) async {
    useDevice();
    await openView(tester, const RemindersView(), data: withRoutines(), size: const Size(360, 1800));
    final model = tester.element(export).read<RemindersViewModel>();
    expect(model.state.items.map((i) => i.id), ['r1', 'r2']);
    model
      ..typeTitle('  Mine  ')
      ..setTime('r2', '21:30');
    final words = Strings.of(Lang.en).t;
    final event = model.events(words).single;
    expect((event.uid, event.title, event.time, event.start), ('item-r2@thinkal', 'Mine', '21:30', '2026-12-22'));
  });

  testWidgets('an injection date is added with a title that names no method', (tester) async {
    useDevice();
    final data = withProfile(
      (p) => p.copyWith(
        contra: () => const Contra(
          uses: [MethodUse(id: 'm1', method: MethodId.injection, start: '2026-12-01', due: '2027-03-01')],
          show: true,
        ),
      ),
    );
    final h = await openView(tester, const RemindersView(), data: data, size: const Size(360, 1800));
    await h.tap(find.text('Health date'));
    final model = tester.element(export).read<RemindersViewModel>();
    final events = model.events(Strings.of(Lang.en).t);
    expect(events.map((e) => e.start), ['2027-02-15', '2027-02-26', '2027-03-01']);
    expect(events.map((e) => e.title).toSet(), {'Health date'});
  });

  testWidgets('pregnancy: no expected period', (tester) async {
    useDevice();
    await openView(tester, const RemindersView(), data: withProfile((p) => p.copyWith(stage: Stage.pregnant)), size: const Size(360, 1800));
    expect(find.text('Expected period, with an alarm 2 days before'), findsNothing);
    expect(find.text('Health date'), findsNothing);
  });

  testWidgets('fits 320 px at 200% in Malayalam', (tester) async {
    useDevice();
    final h = await openView(tester, const RemindersView(), data: withRoutines(), prefs: const Prefs(onboarded: true, lang: Lang.ml), size: const Size(320, 640), textScale: 2);
    await h.tap(find.text(Strings.of(Lang.ml).t('rem.list')));
    expect(tester.takeException(), isNull);
  });
}
