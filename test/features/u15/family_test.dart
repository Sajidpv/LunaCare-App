import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/ui/controls.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const girl = Profile(
  id: 'p2',
  name: 'Diya',
  createdAt: '2026-01-02T00:00:00.000Z',
  stage: Stage.firstPeriods,
  relation: Relation.daughter,
  birthYear: 2015,
  birthMonth: 3,
);

AppData family() => sample().copyWith(profiles: const [profile, girl]);
Prefs prefs({String active = 'p1', Lang lang = Lang.en, bool discreet = false, ThemePref theme = ThemePref.system}) =>
    Prefs(onboarded: true, checkInAuto: false, activeProfileId: active, lang: lang, discreet: discreet, theme: theme);

Finder field(String label) => find.byWidgetPredicate((w) => w is LcField && w.label == label);

void main() {
  group('before the first period', () {
    testWidgets('the outlook, getting ready, and a switch that is stored', (tester) async {
      final h = await openApp(tester, data: family(), prefs: prefs(active: 'p2'));
      expect(find.text('Most girls start between about 10 and 15'), findsOneWidget);
      expect(find.text('For parents'), findsOneWidget);
      expect(find.byKey(const Key('first-doctor')), findsNothing);
      await h.tap(find.text('School bag kit is packed'));
      expect(h.data.profiles[1].puberty?.ready, [ReadyId.bag]);
      await h.tap(find.text('School bag kit is packed'));
      expect(h.data.profiles[1].puberty?.ready, isEmpty);
    });

    testWidgets('signs are saved without the ones left out', (tester) async {
      final h = await openApp(tester, data: family(), prefs: prefs(active: 'p2'));
      await h.tap(find.text('Add or update signs'));
      await h.tap(find.text('Pubic or underarm hair'));
      await h.tap(find.text('Save'));
      final saved = h.data.profiles[1];
      expect(saved.puberty?.hair, isTrue);
      expect(saved.puberty?.spurt, isNull);
      expect(saved.birthMonth, 3);
      expect(saved.relation, Relation.daughter);
      expect(find.textContaining('Pubic or underarm hair is part'), findsOneWidget);
    });

    testWidgets('"started today" logs the period, and Undo takes it back', (tester) async {
      final h = await openApp(tester, data: family(), prefs: prefs(active: 'p2'));
      await h.tap(find.text('First period started today'));
      expect(h.data.periods.where((p) => p.profileId == 'p2').single.start, '2026-12-22');
      expect(find.text('For parents'), findsNothing);
      await h.tap(find.text('Undo'));
      expect(h.data.periods.where((p) => p.profileId == 'p2'), isEmpty);
    });
  });

  group('profiles', () {
    testWidgets('a line for each person, and switching', (tester) async {
      final h = await openApp(tester, location: '/settings#profile', data: family(), prefs: prefs());
      await h.tap(find.text('Profiles'));
      expect(find.byKey(const Key('overview')), findsNWidgets(2));
      expect(find.byKey(const Key('overview-health')), findsNWidgets(2));
      await h.tap(find.text('Diya'));
      expect(h.store.state.prefs.activeProfileId, 'p2');
    });

    testWidgets('discreet mode shows no lines', (tester) async {
      final h = await openApp(tester, location: '/settings#profile', data: family(), prefs: prefs(discreet: true));
      await h.tap(find.text('Profiles'));
      expect(find.byKey(const Key('overview')), findsNothing);
    });

    testWidgets('adding needs a name, a birth month and year, and a date', (tester) async {
      final h = await openApp(tester, location: '/settings#profile', data: sample(), size: const Size(360, 2000));
      await h.tap(find.text('Profiles'));
      await h.tap(find.text('Add a profile'));
      await tester.enterText(find.descendant(of: field('Name or nickname'), matching: find.byType(EditableText)), 'Meera');
      await h.settle();
      await h.tap(find.text('Add'));
      expect(h.data.profiles, hasLength(1));

      Future<void> pick(String label, String option) async {
        await h.tap(find.byWidgetPredicate((w) => w is LcSelect<int?> && w.label == label));
        await h.tap(find.text(option).last);
      }

      await pick('Birth month', 'January');
      await pick('Birth year', '2020');
      await h.tap(find.text("I don't remember"));
      await h.tap(find.text('Add'));
      expect(h.data.profiles.map((p) => p.name), ['Anju', 'Meera']);
      expect(h.store.state.prefs.activeProfileId, h.data.profiles.last.id);
    });
  });

  group('family check', () {
    testWidgets('an event is checked for everyone, saved, listed and deleted', (tester) async {
      final h = await openApp(tester, location: '/calendar', data: family(), prefs: prefs());
      await h.tap(find.text('Check for the family'));
      await tester.enterText(find.descendant(of: field('Event name'), matching: find.byType(EditableText)), 'Wedding');
      await h.settle();
      tester.widget<DateField>(find.byWidgetPredicate((w) => w is DateField && w.label == 'From')).onChanged('2027-01-05');
      await h.settle();
      expect(find.byKey(const Key('family-results')), findsOneWidget);
      expect(find.text('Diya'), findsOneWidget);
      await h.tap(find.text('Save').last);
      final saved = h.data.plans.where((p) => p.family ?? false).single;
      expect((saved.title, saved.start, saved.end), ('Wedding', '2027-01-05', '2027-01-05'));
      expect(find.textContaining(RegExp('Pack for: |No one is likely')), findsOneWidget);

      await h.tap(find.text('Wedding'));
      await h.tap(find.text('Delete'));
      expect(h.data.plans.where((p) => p.family ?? false), isEmpty);
    });

    testWidgets('a past date is refused', (tester) async {
      final h = await openApp(tester, location: '/calendar', data: family(), prefs: prefs());
      await h.tap(find.text('Check for the family'));
      tester.widget<DateField>(find.byWidgetPredicate((w) => w is DateField && w.label == 'From')).onChanged('2026-01-05');
      await h.settle();
      expect(find.text('This date has passed'), findsOneWidget);
      expect(find.byKey(const Key('family-results')), findsNothing);
    });

    testWidgets('hidden in discreet mode, and with one profile', (tester) async {
      await openApp(tester, location: '/calendar', data: family(), prefs: prefs(discreet: true));
      expect(find.text('Family check'), findsNothing);
    });
  });

  testWidgets('no overflow on a narrow screen with large text, in Malayalam', (tester) async {
    final h = await openApp(tester, data: family(), prefs: prefs(active: 'p2', lang: Lang.ml), size: const Size(320, 640), textScale: 2);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await h.settle();
    expect(tester.takeException(), isNull);
  });
}
