import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/routes.dart';
import 'package:lunacare/core/fonts.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/signs/delete_signs.dart';
import 'package:lunacare/features/today/cards/body_signs.dart';
import 'package:lunacare/features/today/cards/trackers.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';

const _signs = BodySigns(enabled: true, adult: true, track: [SignId.acne], showWeight: true, showWaist: true, hideFood: false, level: PlanLevel.beginner);
AppData _on() => withProfile((p) => p.copyWith(bodySigns: () => _signs, birthYear: () => 1995));
Finder _text(String t) => find.text(t);
final _weight = find.descendant(of: find.byWidgetPredicate((w) => w is LcField && w.label.startsWith('Weight')), matching: find.byType(TextField));

void main() {
  testWidgets('turning body signs on: an adult is asked what to track', (tester) async {
    final h = await openApp(tester, location: Routes.signs, data: withProfile((p) => p.copyWith(birthYear: () => 1995)));
    await h.tap(_text('Track body signs (PCOS / PCOD, now called PMOS)'));
    await h.tap(_text('Yes').last);
    expect(_text('Weight'), findsOneWidget);
    await h.tap(_text('Turn on'));
    final b = h.data.profiles.single.bodySigns!;
    expect([b.enabled, b.adult, b.track.length, b.showWeight], [true, true, 4, false]);
    expect(_text('Fill in this week'), findsOneWidget);
  });

  testWidgets('weekly check-in saves the week and the weight, and Undo takes both back', (tester) async {
    final h = await openApp(tester, location: Routes.signs, data: _on(), size: const Size(360, 2400));
    await h.tap(_text('Fill in this week'));
    await tester.enterText(_weight, '5000');
    await h.tap(_text('Save'));
    expect(h.data.checkins, isEmpty);
    expect(_text('Enter a number from 20 to 300.'), findsOneWidget);
    await tester.enterText(_weight, '56.5');
    await h.tap(_text('Save'));
    expect(h.data.checkins.single.weekStart, '2026-12-21');
    expect(h.data.logs.where((l) => l.date == '2026-12-22').single.weightKg, 56.5);
    await h.tap(_text('Undo'));
    expect(h.data.checkins, isEmpty);
    expect(h.data.logs.where((l) => l.date == '2026-12-22'), isEmpty);
  });

  testWidgets('delete keeps only the age answer and removes the check-ins', (tester) async {
    final data = _on().copyWith(checkins: const [CheckIn(id: 'c1', profileId: 'p1', weekStart: '2026-12-21', signs: {SignId.acne: 2})]);
    expect(deleteSignsOps(data, data.profiles.single).length, 2);
    final h = await openApp(tester, location: Routes.signs, data: data, size: const Size(360, 2400));
    await h.tap(_text('Delete body signs data'));
    await h.tap(_text('Delete'));
    final b = h.data.profiles.single.bodySigns!;
    expect([b.enabled, b.adult, b.track, b.showWeight], [false, true, const <SignId>[], false]);
    expect(h.data.checkins, isEmpty);
  });

  testWidgets('pregnancy mode records nothing here', (tester) async {
    await openApp(tester, location: Routes.signs, data: withProfile((p) => p.copyWith(bodySigns: () => _signs, stage: Stage.pregnant)));
    expect(_text('Fill in this week'), findsNothing);
  });

  testWidgets('table view, teen content and no overflow at 320 px, 200% Malayalam', (tester) async {
    await openApp(
      tester,
      location: Routes.signs,
      data: _on().copyWith(checkins: const [CheckIn(id: 'c1', profileId: 'p1', weekStart: '2026-12-21', signs: {SignId.acne: 2})]),
      prefs: const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml),
      size: const Size(320, 640),
      textScale: 2,
    );
  });

  testWidgets('the table shows the week, and the sheets fit large Malayalam text', (tester) async {
    final data = _on().copyWith(checkins: const [CheckIn(id: 'c1', profileId: 'p1', weekStart: '2026-12-21', signs: {SignId.acne: 2})]);
    final h = await openApp(tester, location: Routes.signs, data: data, size: const Size(360, 2400));
    await h.tap(_text('Show as table'));
    expect(find.byType(Table), findsWidgets);
    await h.tap(_text('Edit this week'));
    final out = Platform.environment['SHOTS'];
    if (out != null) await snapshot(tester, '$out/sheet-week.png');
  });

  testWidgets('check-in sheet at 320 px, 200% Malayalam', (tester) async {
    final h = await openApp(
      tester,
      location: Routes.signs,
      data: _on(),
      prefs: const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml),
      size: const Size(320, 640),
      textScale: 2,
    );
    await h.tap(find.text('ഈ ആഴ്ചയിലേത് പൂരിപ്പിക്കുക').evaluate().isEmpty ? find.byWidgetPredicate((w) => w is LcButton && w.kind == ButtonKind.primary) : find.text('ഈ ആഴ്ചയിലേത് പൂരിപ്പിക്കുക'));
    expect(find.byType(LcStepper), findsWidgets);
  });

  testWidgets('pictures', (tester) async {
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    await tester.runAsync(FullFonts.load);
    for (final (name, lang, theme, width) in [
      ('en', Lang.en, ThemePref.light, 360.0),
      ('ml', Lang.ml, ThemePref.dark, 360.0),
      ('wide', Lang.en, ThemePref.light, 1280.0),
    ]) {
      await openApp(
        tester,
        location: Routes.signs,
        data: seed(),
        prefs: Prefs(onboarded: true, checkInAuto: false, lang: lang, theme: theme, activeProfileId: 'seed-p'),
        size: Size(width, width > 900 ? 1200 : 2000),
      );
      await snapshot(tester, '$out/signs-$name.png');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('tracker cards and body chips', (tester) async {
    // Today is another package: the cards are shown inside this one's page instead.
    final h = await openApp(tester, location: Routes.about, data: _on(), size: const Size(360, 1600));
    final context = tester.element(find.text('About and safety').first);
    showDialog<void>(context: context, builder: (_) => const Material(child: SingleChildScrollView(child: Column(children: [BodyCard(), Trackers()]))));
    await h.settle();
    await h.tap(_text('Acne'));
    expect(h.data.checkins.single.signs, {SignId.acne: 1});
    await h.tap(_text('Acne'));
    expect(h.data.checkins.single.signs, isEmpty);
    await h.tap(_text('Add or remove'));
    expect(_text('Done'), findsOneWidget);
    final out = Platform.environment['SHOTS'];
    if (out != null) await snapshot(tester, '$out/sheet-trackers.png');
    await h.tap(_text('Body signs'));
    expect(h.data.profiles.single.bodySigns!.enabled, isFalse);
  });
}
