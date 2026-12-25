import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/data/backup.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';
import '../u12/support.dart' show useDevice;

final en = Strings.of(Lang.en);

Finder button(String text) => find.widgetWithText(LcButton, text);

Future<Harness> open(WidgetTester tester, {Size size = const Size(360, 900), double textScale = 1}) =>
    openApp(tester, location: '/welcome', size: size, textScale: textScale);

/// Steps 1 to 3.
Future<void> aboutHer(Harness h, {String year = '1995'}) async {
  await h.tap(button('English'));
  await h.tap(button(en.t('ob.continue')));
  await h.tester.enterText(find.byKey(const Key('welcome-name')), 'Anju');
  await h.tap(find.text('–').first);
  await h.tap(find.text('March').last);
  await h.tap(find.text('–').first);
  await h.tester.scrollUntilVisible(find.text(year).last, -200, scrollable: find.byType(Scrollable).last);
  await h.tap(find.text(year).last);
}

/// The date picker opens at the machine's own today, but never past the app's.
final picked = todayLocal().compareTo('2026-12-22') < 0 ? todayLocal() : '2026-12-22';

Future<void> pickDate(Harness h, String label) async {
  await h.tap(find.descendant(of: find.widgetWithText(DateField, label), matching: find.text('dd/mm/yyyy')));
  await h.tap(find.text('OK'));
}

String opt(String key) => en.t('ob.optional', {'label': en.t(key)});

Future<void> yearOf(Harness h, int year) async {
  await h.tap(find.text('–').first);
  await h.tap(find.text('March').last);
  await h.tap(find.text('–').first);
  await h.tester.scrollUntilVisible(find.text('$year').last, 200, scrollable: find.byType(Scrollable).last);
  await h.tap(find.text('$year').last);
}

void main() {
  testWidgets('mandatory answers cannot be passed, and there is no Skip', (tester) async {
    final h = await open(tester);
    await h.tap(button('English'));
    expect(find.text(en.t('welcome.step', {'step': 2, 'total': 6})), findsOneWidget);
    await h.tap(button(en.t('ob.continue')));
    expect(find.textContaining('Skip'), findsNothing);
    await h.tap(button(en.t('ob.continue')));
    expect(find.text(en.t('ob.required')), findsOneWidget);
    expect(find.text(en.t('welcome.about')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('welcome-name')), '   ');
    await h.settle();
    await h.tap(button(en.t('ob.continue')));
    expect(find.text(en.t('welcome.about')), findsOneWidget);
    await h.tap(button(en.t('action.back')));
    expect(find.text(en.t('privacy.onDevice')), findsOneWidget);
    expect(find.text(en.t('ob.required')), findsNothing);
    expect(h.data.profiles, isEmpty);
  });

  testWidgets('a length is put within its limits when the box is left, not as it is typed', (tester) async {
    final h = await open(tester);
    await aboutHer(h);
    await h.tap(button(en.t('ob.continue')));
    Finder box(String key) => find.descendant(of: find.widgetWithText(FieldFrame, opt(key)), matching: find.byType(EditableText));
    String shown(String key) => tester.widget<EditableText>(box(key)).controller.text;
    Future<void> type(String key, String text) async {
      await tester.ensureVisible(box(key));
      await tester.showKeyboard(box(key));
      // One key at a time, after what is already there.
      for (final digit in text.split('')) {
        tester.testTextInput.enterText(shown(key) + digit);
        await tester.pump();
      }
    }

    await type('welcome.cycle', '28');
    expect(shown('welcome.cycle'), '28');
    await type('ob.length', '40');
    expect(shown('ob.length'), '40');
    tester.binding.focusManager.primaryFocus?.unfocus();
    await h.settle();
    expect((shown('welcome.cycle'), shown('ob.length')), ('28', '14'));
    // The buttons go on from the number that counts.
    await h.tap(button('−').last);
    expect(shown('ob.length'), '13');

    await pickDate(h, en.t('welcome.lastStart'));
    await h.tap(button(en.t('ob.continue')));
    await h.tap(button(en.t('ob.continue')));
    await h.tap(button(en.t('welcome.finish')));
    expect((h.data.profiles.single.typicalCycle, h.data.profiles.single.typicalPeriod), (28, 13));
  });

  testWidgets('an adult: period, optional answers, PIN and recovery code', (tester) async {
    final h = await open(tester);
    await aboutHer(h, year: '1995');
    await h.tap(button(en.t('ob.continue')));
    // No date yet.
    await h.tap(button(en.t('ob.continue')));
    expect(find.text(en.t('ob.required')), findsOneWidget);
    await pickDate(h, en.t('welcome.lastStart'));
    await h.tap(button('+').first);
    await h.tap(button(en.t('ob.continue')));
    await h.tap(find.text(opt('ob.pcos')));
    await h.tap(find.text(opt('ob.peri')));
    await h.tap(find.text(en.t('prod.cup')));
    await tester.enterText(find.byType(TextField), 'Iron');
    await h.settle();
    expect(find.text(opt('ob.time')), findsOneWidget);
    await h.tap(button(en.t('ob.continue')));
    await tester.enterText(find.byKey(const Key('welcome-pin')), '123');
    await h.settle();
    await h.tap(button(en.t('welcome.finish')));
    expect(find.text(en.t('lock.sixDigits')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('welcome-pin')), '123456');
    await tester.enterText(find.byKey(const Key('welcome-again')), '123450');
    await h.settle();
    await h.tap(button(en.t('welcome.finish')));
    expect(find.text(en.t('lock.mismatch')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('welcome-again')), '123456');
    await h.settle();
    await h.tap(button(en.t('welcome.finish')));
    final code = tester.widget<SelectableText>(find.byKey(const Key('recovery-code'))).data!;
    expect(h.data.profiles, isEmpty, reason: 'nothing is saved before the code is confirmed');
    await tester.enterText(find.byType(TextField), code.substring(code.length - 4));
    await h.settle();
    await h.tap(button(en.t('code.done')));
    await h.settle();
    final p = h.data.profiles.single;
    expect((p.name, p.birthMonth, p.birthYear, p.stage), ('Anju', 3, 1995, Stage.cycling));
    expect(p.typicalCycle, 16);
    expect(p.peri?.on, isTrue);
    expect(p.products?.using, [ProductId.cup]);
    expect(p.products?.adult, isTrue);
    expect(p.bodySigns?.track, SignId.values);
    expect(h.data.periods.single.start, picked);
    expect(h.data.items.single.name, 'Iron');
    expect(h.store.state.pinEnabled, isTrue);
    expect(h.store.state.prefs.onboarded, isTrue);
    expect(h.store.state.prefs.activeProfileId, p.id);
    expect(find.text(en.t('welcome.finish')), findsNothing);
  });

  testWidgets('a teenager is not asked the adult questions; no PIN is needed', (tester) async {
    final h = await open(tester);
    await h.tap(button('English'));
    await h.tap(button(en.t('ob.continue')));
    await tester.enterText(find.byKey(const Key('welcome-name')), 'Meenu');
    await yearOf(h, 2012);
    await h.tap(button(en.t('ob.continue')));
    await h.tap(find.text(en.t('welcome.dontRemember')));
    await h.tap(button(en.t('ob.continue')));
    expect(find.text(opt('ob.peri')), findsNothing);
    expect(find.text(opt('ob.method')), findsNothing);
    await h.tap(find.text(opt('ob.pcos')));
    await h.tap(button(en.t('ob.continue')));
    await h.tap(button(en.t('welcome.finish')));
    final p = h.data.profiles.single;
    expect(p.bodySigns?.adult, isFalse);
    expect(p.bodySigns?.track, [SignId.acne, SignId.hairGrowth]);
    expect(h.data.periods, isEmpty);
    expect(h.store.state.pinEnabled, isFalse);
    expect(h.store.state.prefs.onboarded, isTrue);
  });

  testWidgets('pregnant: a date or "I don’t remember"', (tester) async {
    final h = await open(tester);
    await aboutHer(h);
    await h.tap(find.text(en.t('stage.pregnant')));
    await h.tap(button(en.t('ob.continue')));
    await h.tap(button(en.t('ob.continue')));
    expect(find.text(en.t('ob.required')), findsOneWidget);
    await pickDate(h, en.t('preg.lmp'));
    await h.tap(button(en.t('ob.continue')));
    expect(find.text(opt('ob.products')), findsNothing);
    await h.tap(button(en.t('ob.continue')));
    await h.tap(button(en.t('welcome.finish')));
    final p = h.data.profiles.single;
    expect((p.pregnancy?.basis, p.pregnancy?.date, p.pregnancy?.startedOn), (PregnancyBasis.lmp, picked, '2026-12-22'));
  });

  testWidgets('restoring a backup finishes the welcome', (tester) async {
    final device = useDevice();
    final h = await open(tester);
    await tester.runAsync(() async {
      device.picked = await createBackup(sample(), const Prefs(onboarded: true), exportedAt: '2026-12-01T00:00:00.000Z', iterations: 10);
    });
    await h.tap(button('English'));
    await h.tap(button(en.t('welcome.restore')));
    await h.tap(button(en.t('backup.choose')));
    await h.tap(button(en.t('backup.replace')));
    await h.settle();
    expect(h.data.periods, hasLength(3));
    expect(h.store.state.prefs.onboarded, isTrue);
    expect(find.text(en.t('privacy.onDevice')), findsNothing);
  });

  testWidgets('fits 320 px at 200% in Malayalam, every step', (tester) async {
    final h = await open(tester, size: const Size(320, 640), textScale: 2);
    final ml = Strings.of(Lang.ml);
    expect(tester.takeException(), isNull);
    await h.tap(button('മലയാളം'));
    await h.tap(button(ml.t('ob.continue')));
    await tester.enterText(find.byKey(const Key('welcome-name')), 'അഞ്ജു');
    // The focused name field scrolls itself back into view first.
    await tester.ensureVisible(find.byType(LcSelect<int?>).first);
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 2; i++) {
      await h.tap(find.descendant(of: find.byType(LcSelect<int?>).at(i), matching: find.byType(Pressable)));
      await h.tap(find.byType(PopupMenuItem<(int?,)>).at(1));
    }
    expect(tester.takeException(), isNull);
    // Born this year: a child. Continue with the stage as it is.
    await h.tap(button(ml.t('ob.continue')));
    await h.tap(find.text(ml.t('welcome.dontRemember')));
    expect(tester.takeException(), isNull);
    await h.tap(button(ml.t('ob.continue')));
    expect(tester.takeException(), isNull);
    await h.tap(button(ml.t('ob.continue')));
    expect(find.byKey(const Key('welcome-pin')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
