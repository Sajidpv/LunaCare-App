import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

Finder text(String s) => find.text(s, skipOffstage: true);

void main() {
  testWidgets('the list, a view, and back to the list', (tester) async {
    final h = await openApp(tester, location: '/settings', data: sample());
    expect(text('Settings'), findsOneWidget);
    expect(text('Anju, Has periods'), findsNothing, reason: 'words of the stage come from the strings');
    for (final s in ['About you', 'Profile', 'Cycle settings', 'Language and display', 'Delete all data']) {
      expect(find.text(s), findsWidgets, reason: s);
    }
    await h.tap(find.byKey(const Key('row-profile')));
    expect(text('Edit'), findsOneWidget);
    await h.tap(find.bySemanticsLabel('Back'));
    expect(text('Settings'), findsOneWidget);
    expect(text('Edit'), findsNothing);
  });

  testWidgets('an unknown view shows the list; pregnancy only when it applies', (tester) async {
    await openApp(tester, location: '/settings#nothing', data: sample());
    expect(text('Settings'), findsOneWidget);
    expect(find.byKey(const Key('row-pregnancy')), findsNothing);
  });

  testWidgets('profile is read only until Edit; Cancel drops, Save stores', (tester) async {
    final h = await openApp(tester, location: '/settings#profile', data: sample());
    expect(find.byType(EditableText), findsNothing);
    await h.tap(text('Edit'));
    await tester.enterText(find.byType(EditableText).first, 'Meera');
    await h.settle();
    await h.tap(text('Cancel'));
    expect(h.data.profiles.single.name, 'Anju');
    expect(find.byType(EditableText), findsNothing);

    await h.tap(text('Edit'));
    await tester.enterText(find.byType(EditableText).first, '  ');
    await h.settle();
    await h.tap(text('Save'));
    expect(h.data.profiles.single.name, 'Anju');
    expect(text('Enter a name.'), findsOneWidget);

    await tester.enterText(find.byType(EditableText).first, 'Meera');
    await h.settle();
    await h.tap(text('Save'));
    expect(h.data.profiles.single.name, 'Meera');
    expect(text('Edit'), findsOneWidget);
  });

  testWidgets('leaving an edit says it is not saved, and Resume brings it back', (tester) async {
    final h = await openApp(tester, location: '/settings', data: sample());
    await h.tap(find.byKey(const Key('row-profile')));
    await h.tap(text('Edit'));
    await tester.enterText(find.byType(EditableText).first, 'Meera');
    await h.settle();
    await h.tap(find.bySemanticsLabel('Back'));
    expect(text('Settings'), findsOneWidget);
    expect(text('Go back'), findsOneWidget);
    await h.tap(text('Go back'));
    expect(find.text('Meera'), findsOneWidget);
    expect(text('Save'), findsOneWidget);
    expect(h.data.profiles.single.name, 'Anju');
    await h.tap(text('Cancel'));
    await tester.pump(const Duration(seconds: 9));
  });

  testWidgets('cycle: a number out of range is refused, a good one saved', (tester) async {
    final h = await openApp(tester, location: '/settings#cycle', data: sample());
    // The first Edit: "What I use" below has its own.
    await h.tap(text('Edit').first);
    await tester.enterText(find.byType(EditableText).first, '5');
    await h.settle();
    await h.tap(text('Save'));
    expect(h.data.profiles.single.typicalCycle, isNull);
    await tester.enterText(find.byType(EditableText).first, '30');
    await h.settle();
    await h.tap(text('Save'));
    expect(h.data.profiles.single.typicalCycle, 30);
    await tester.pump(const Duration(seconds: 9));
  });

  testWidgets('display choices take effect at once', (tester) async {
    final h = await openApp(tester, location: '/settings#display', data: sample());
    await h.tap(text('Monday'));
    await h.tap(text('°F'));
    expect(h.store.state.prefs.weekStart, 1);
    expect(h.store.state.prefs.tempUnit, TempUnit.f);
  });

  testWidgets('deleting a second profile keeps family events', (tester) async {
    final two = sample().copyWith(
      profiles: [profile, profile.copyWith(id: 'p2', name: 'Meera')],
      plans: const [
        Plan(id: 'f', profileId: 'p1', title: 'Wedding', start: '2027-01-01', end: '2027-01-01', kind: PlanKind.plan, family: true),
        Plan(id: 'o', profileId: 'p1', title: 'Own', start: '2027-01-01', end: '2027-01-01', kind: PlanKind.plan),
      ],
    );
    final h = await openApp(tester, location: '/settings#profile', data: two, prefs: const Prefs(onboarded: true, checkInAuto: false, activeProfileId: 'p1'));
    await h.tap(text('Delete this profile'));
    await h.tap(text('Delete'));
    expect(h.data.profiles.map((p) => p.id), ['p2']);
    expect(h.data.periods, isEmpty);
    expect(h.data.plans.map((p) => (p.id, p.profileId)), [('f', 'p2')]);
  });

  testWidgets('delete all: the word, then the question', (tester) async {
    final h = await openApp(tester, location: '/settings#erase', data: sample());
    await h.tap(text('Delete all data').last);
    await h.tap(text('Next'));
    expect(text('Cancel'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'DELETE');
    await h.settle();
    await h.tap(text('Next'));
    await h.tap(text('Delete all data').last);
    expect(h.data.profiles, isEmpty);
  });

  testWidgets('each view fits 320 px at 200% in Malayalam, and discreet', (tester) async {
    for (final view in ['', '#profile', '#cycle', '#display', '#erase']) {
      await openApp(
        tester,
        location: '/settings$view',
        data: seed(),
        size: const Size(320, 740),
        textScale: 2,
        prefs: const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml, discreet: true),
      );
      expect(tester.takeException(), isNull, reason: view);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
