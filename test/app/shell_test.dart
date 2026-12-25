library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/actions.dart';
import 'package:lunacare/app/cover.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/data/store.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/lock/lock_page.dart';
import 'package:lunacare/features/welcome/welcome_page.dart';
import 'package:lunacare/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/harness.dart';
import '../helpers/sample.dart';

void main() {
  testWidgets('a first visit leads to the welcome steps', (tester) async {
    await openApp(tester, location: '/calendar');
    expect(find.byType(WelcomePage), findsOneWidget);
  });

  testWidgets('an unknown address says so, and leads to Today', (tester) async {
    final h = await openApp(tester, location: '/no/such/page', data: sample());
    expect(find.text('Page not found'), findsOneWidget);
    await h.tap(find.text('Go to Today'));
    expect(find.text('Anju'), findsOneWidget);
  });

  testWidgets('a pregnancy page is not built for another stage', (tester) async {
    await openApp(tester, location: '/weeks/timer', data: sample());
    expect(find.text('This page is for pregnancy mode'), findsOneWidget);
    expect(find.textContaining('To be ported'), findsNothing);
  });

  testWidgets('About: the words, Back, and the section colours', (tester) async {
    final h = await openApp(
      tester,
      location: '/about',
      data: withProfile((p) => p.copyWith(stage: Stage.pregnant)),
    );
    expect(find.text('Emergencies'), findsOneWidget);
    expect(
      tester.element(find.text('Emergencies')).colors.bg,
      LcColors.resolve(dark: false, section: null).bg.withValues(red: 1, green: 0xF3 / 255, blue: 0xEA / 255),
    );
    await h.tap(find.bySemanticsLabel('Back'));
    expect(find.text('Emergencies'), findsNothing);
  });

  testWidgets('while locked nothing of her is in the tree, and the page comes back', (tester) async {
    final h = await openApp(tester, location: '/about', data: sample());
    await tester.runAsync(() => h.store.enablePin('123456'));
    await tester.runAsync(h.store.lock);
    await h.settle();
    expect(find.byType(LockPage), findsOneWidget);
    expect(find.text('Emergencies'), findsNothing);
    await tester.enterText(find.byKey(const Key('pin')), '000000');
    await h.settle();
    expect(find.text('That PIN is not right.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('pin')), '123456');
    await h.settle();
    expect(find.text('Emergencies'), findsOneWidget);
  });

  testWidgets('Hide covers, keeps the page, and is explained once', (tester) async {
    final h = await openApp(tester, location: '/about', data: sample());
    await h.tap(find.text('Hide'));
    expect(find.byType(HideCover), findsOneWidget);
    expect(find.text('Emergencies'), findsNothing);
    await h.tap(find.text(Strings.of(Lang.en).t('calendar.today')));
    expect(find.byType(HideCover), findsNothing);
    expect(find.text('About Hide'), findsOneWidget);
    await h.tap(find.text('Got it'));
    await h.tap(find.text('Hide'));
    await h.tap(find.text(Strings.of(Lang.en).t('calendar.today')));
    expect(find.text('About Hide'), findsNothing);
    expect(find.text('Emergencies'), findsOneWidget);
  });

  testWidgets('the language changes in place', (tester) async {
    final h = await openApp(tester, location: '/about', data: sample());
    await tester.runAsync(() => h.store.setPrefs((p) => p.copyWith(lang: Lang.ml)));
    await h.settle();
    expect(find.text(Strings.of(Lang.ml).t('about.title')), findsOneWidget);
  });

  testWidgets('a save says so and can be undone', (tester) async {
    final h = await openApp(tester, data: sample());
    final toasts = ToastCubit();
    final actions = AppActions(h.store, toasts);
    await tester.runAsync(() => actions.run([Remove(Kind.plans, 'pl1')], 'Saved', undo: 'Undo'));
    expect(h.data.plans, isEmpty);
    toasts.state!.actions.first.run();
    await h.settle();
    expect(h.data.plans.single.title, 'Kochi trip');
    await toasts.close();
  });

  for (final (name, size, scale) in [('small phone, large text', const Size(320, 640), 2.0), ('desktop', const Size(1280, 900), 1.0)]) {
    for (final lang in Lang.values) {
      testWidgets('nothing overflows: $name, ${lang.name}', (tester) async {
        for (final location in ['/', '/about', '/settings', '/403', '/nope']) {
          await openApp(
            tester,
            location: location,
            data: sample(),
            prefs: Prefs(onboarded: true, lang: lang),
            size: size,
            textScale: scale,
          );
        }
      });
    }
  }
}
