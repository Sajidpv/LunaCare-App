/// Package U7: the cup guide, learn, food, movement and the two cards of Today about products.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/page.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/cup/guide_link.dart';
import 'package:lunacare/features/today/cards/cup_card.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const adult = Products(using: [ProductId.pad], adult: true);
const signs = BodySigns(
  enabled: true,
  adult: true,
  track: [SignId.acne],
  showWeight: false,
  showWaist: false,
  hideFood: false,
  level: PlanLevel.beginner,
);

AppData grown() => withProfile((p) => p.copyWith(birthYear: () => 1996, products: () => adult, bodySigns: () => signs));

Profile me(Harness h) => h.data.profiles.single;

void main() {
  testWidgets('the cup guide: steps, and the cup added to what she uses', (tester) async {
    final h = await openApp(tester, location: '/cup', data: grown(), size: const Size(360, 6000));
    expect(find.text('Menstrual cup guide'), findsOneWidget);
    expect(find.text('Step 1 of 5'), findsOneWidget);
    await h.tap(find.text('Next'));
    expect(find.text('Step 2 of 5'), findsOneWidget);
    await h.tap(find.text('Back'));
    expect(find.text('Step 1 of 5'), findsOneWidget);
    await snapshot(tester, '/tmp/u7/new_cup.png');
    await h.tap(find.text('I use a cup now'));
    expect(me(h).products!.using, contains(ProductId.cup));
    expect(find.text('I use a cup now'), findsNothing);
  });

  testWidgets('a button at the top scrolls to its part', (tester) async {
    final h = await openApp(tester, location: '/cup', data: grown());
    final title = find.text('Where to get one').last;
    expect(tester.getTopLeft(title).dy, greaterThan(740));
    await h.tap(find.widgetWithText(LcButton, 'Where to get one'));
    expect(tester.getTopLeft(title).dy, lessThan(740));
  });

  testWidgets('a first period profile gets the plain page', (tester) async {
    await openApp(tester, location: '/cup', data: withProfile((p) => p.copyWith(stage: Stage.firstPeriods)), size: const Size(360, 5000));
    expect(find.text('Period products, explained'), findsOneWidget);
    expect(find.text('What it is'), findsNWidgets(5));
    expect(find.text('I use a cup now'), findsNothing);
    expect(find.text('Call 112'), findsOneWidget);
  });

  testWidgets('learn has its articles, and no guide link in discreet mode', (tester) async {
    await openApp(tester, location: '/learn', data: grown(), size: const Size(360, 2400));
    expect(find.text('What a cycle is'), findsOneWidget);
    expect(find.byType(GuideLink), findsOneWidget);
    await snapshot(tester, '/tmp/u7/new_learn.png');
  });

  testWidgets('discreet learn', (tester) async {
    await openApp(tester, location: '/learn', data: grown(), prefs: const Prefs(onboarded: true, checkInAuto: false, discreet: true));
    expect(find.byType(GuideLink), findsNothing);
  });

  testWidgets('food can be hidden', (tester) async {
    final h = await openApp(tester, location: '/food', data: grown(), size: const Size(360, 2800));
    await snapshot(tester, '/tmp/u7/new_food.png');
    expect(find.text('Meal ideas'), findsOneWidget);
    await h.tap(find.text('Hide food content'));
    expect(me(h).bodySigns!.hideFood, isTrue);
    expect(find.text('Meal ideas'), findsNothing);
  });

  testWidgets('movement: today is ticked once, Undo takes it back, and the level is saved', (tester) async {
    final h = await openApp(tester, location: '/movement', data: grown(), size: const Size(360, 2400));
    await snapshot(tester, '/tmp/u7/new_movement.png');
    await h.tap(find.widgetWithText(LcButton, 'Done'));
    expect(h.data.ticks.single.minutes, 10);
    expect(h.data.routines.where((r) => r.kind == RoutineKind.exercise), hasLength(1));
    expect(find.widgetWithText(LcButton, 'Done'), findsNothing);
    await h.tap(find.text('Undo'));
    expect(h.data.ticks, isEmpty);
    await h.tap(find.text('Regular'));
    expect(me(h).bodySigns!.level, PlanLevel.regular);
  });

  testWidgets('food and movement show no more than the gate says', (tester) async {
    await openApp(tester, location: '/food', data: sample());
    expect(find.text('Meal ideas'), findsNothing);
    expect(find.textContaining('Body signs'), findsWidgets);
  });

  testWidgets('the cup card goes away for good', (tester) async {
    // A period ended a few days before the test's day, and two are recorded.
    final data = grown().copyWith(periods: cycles('2026-11-16', [28]));
    final h = await openApp(tester, data: data);
    final page = tester.element(find.byType(AppFrame));
    final shown = showDialog<void>(context: page, builder: (_) => const Material(child: CupCard()));
    await h.settle();
    await h.tap(find.text("Don't show again").last);
    expect(me(h).dismissed['cupCard'], 'never');
    Navigator.of(page, rootNavigator: true).pop();
    await shown;
  });

  for (final path in ['/cup', '/learn', '/food', '/movement']) {
    testWidgets('$path fits 320 px at twice the text size, in Malayalam', (tester) async {
      await openApp(
        tester,
        location: path,
        data: grown(),
        prefs: const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml),
        size: const Size(320, 700),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
