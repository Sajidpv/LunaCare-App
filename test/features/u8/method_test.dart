/// Package U8: contraception.
// Sheets are opened and left open while the test answers them.
// ignore_for_file: unawaited_futures
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/page.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/method/pack_method.dart';
import 'package:lunacare/features/settings/settings_page.dart';
import 'package:lunacare/features/settings/views/sex_settings.dart';
import 'package:lunacare/features/shared/log_sheet.dart';
import 'package:lunacare/features/today/cards/health_part.dart';
import 'package:lunacare/features/today/cards/method_today.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const today = '2026-12-22';
const ready = Prefs(onboarded: true, checkInAuto: false);
const copper = MethodUse(id: 'm1', method: MethodId.copper, start: '2026-11-25', kind: MethodKind.cu380a, replaceBy: '2036-11-25');

AppData grown([List<MethodUse> uses = const [], bool show = true]) =>
    withProfile((p) => p.copyWith(birthYear: () => 1996, contra: () => Contra(uses: uses, show: show)));

extension on Harness {
  Profile get me => data.profiles.single;
  BuildContext get page => tester.element(find.byType(AppFrame));
  Future<void> press(String text) => tap(find.text(text).last);

  /// Puts a card of Today or Settings on screen by itself.
  Future<void> card(Widget child) async {
    showDialog<void>(context: page, builder: (_) => Material(child: SingleChildScrollView(child: child)));
    await settle();
  }
}

void main() {
  testWidgets('a method is chosen, the PIN is offered, and it can be stopped', (tester) async {
    final h = await openApp(tester, location: '/method', data: grown(), size: const Size(360, 1400));
    expect(find.text('No method'), findsOneWidget);
    await h.press('Choose method');
    await h.tap(find.byType(LcSelect<MethodId?>));
    await h.press('Implant');
    await h.press('Save');
    final use = h.me.contra!.uses.single;
    expect((use.method, use.start, use.replaceBy), (MethodId.implant, today, '2029-12-22'));
    expect(h.me.hormonal, isTrue);
    expect(h.me.dismissed['pinAsk'], '1');
    expect(find.text('Set PIN'), findsOneWidget);
    await h.press('Not now');
    expect(find.text('Since 22 December 2026'), findsOneWidget);
    await h.press('Stopped, no new method');
    expect(h.me.contra!.uses.single.end, today);
    expect(h.me.hormonal, isFalse);
    expect(find.text('Past methods'), findsOneWidget);
  });

  testWidgets('a Copper T page', (tester) async {
    final h = await openApp(tester, location: '/method', data: grown([copper]), size: const Size(360, 1700));
    await snapshot(tester, '/tmp/u8/new_method.png');
    expect(find.text('See a doctor the same day'), findsOneWidget);
    await h.press('Check-up done');
    expect(h.me.contra!.uses.single.checked, today);
  });

  testWidgets('Chhaya adds its two reminders', (tester) async {
    const chhaya = MethodUse(id: 'm1', method: MethodId.chhaya, start: today);
    final h = await openApp(tester, location: '/method', data: grown([chhaya]), size: const Size(360, 1700));
    await h.press('Add the two reminders to Kit');
    final made = h.data.items.where((i) => i.name == 'Chhaya').toList()..sort((a, b) => a.start!.compareTo(b.start!));
    // A Tuesday: twice a week on Tuesday and Friday, then weekly on Tuesday from March.
    expect(made.map((i) => (i.start, i.end, i.days!.join())), [(today, '2027-03-21', '25'), ('2027-03-22', null, '2')]);
    expect(h.me.contra!.uses.single.itemIds, hasLength(2));
  });

  testWidgets('under 18, discreet and age not known', (tester) async {
    await openApp(tester, location: '/method', data: withProfile((p) => p.copyWith(birthYear: () => 2012)));
    expect(find.text('This page is for adults.'), findsOneWidget);
  });

  testWidgets('discreet mode', (tester) async {
    await openApp(tester, location: '/method', data: grown([copper]), prefs: const Prefs(onboarded: true, checkInAuto: false, discreet: true));
    expect(find.text('Turn off discreet mode to see these notes.'), findsOneWidget);
  });

  testWidgets('age not known is asked', (tester) async {
    final h = await openApp(tester, location: '/method', data: sample());
    await h.press('Yes');
    expect(h.me.contra!.adult, isTrue);
    expect(find.text('Choose method'), findsOneWidget);
  });

  testWidgets('Set PIN closes the log sheet too', (tester) async {
    final h = await openApp(tester, data: grown(), size: const Size(360, 1400));
    showLogSheet(h.page, today);
    await h.settle();
    await h.press('Add sex notes');
    await h.press('Set PIN');
    expect(find.textContaining('Notes for'), findsNothing);
    expect(find.text('Set PIN'), findsNothing);
    expect(h.me.showIntimacy, isTrue);
    expect(tester.widget<SettingsPage>(find.byType(SettingsPage)).view, 'privacy');
  });

  testWidgets('Today: the method line, and the worried sheet after an unmarked day', (tester) async {
    final data = grown([copper.copyWith(method: MethodId.condom)]).copyWith(logs: [log('2026-12-21').copyWith(intimacy: () => Intimacy.unprotected)]);
    final h = await openApp(tester, data: data.copyWith(profiles: [data.profiles.single.copyWith(showIntimacy: true)]));
    await h.card(const Column(children: [MethodToday(part: HealthPart.urgent), MethodToday(part: HealthPart.rest)]));
    await snapshot(tester, '/tmp/u8/new_today.png');
    await h.press('Worried about pregnancy?');
    expect(find.textContaining('Levonorgestrel pill'), findsOneWidget);
    
  });

  testWidgets('Today: the worry row is put away', (tester) async {
    final data = grown([copper.copyWith(method: MethodId.condom)]).copyWith(logs: [log('2026-12-21').copyWith(sex: () => const SexNote(broke: true))]);
    final h = await openApp(tester, data: data.copyWith(profiles: [data.profiles.single.copyWith(showIntimacy: true)]));
    await h.card(const MethodToday(part: HealthPart.rest));
    await h.press('Not now');
    expect(h.me.dismissed['ec'], '2026-12-21');
    expect(find.text('Worried about pregnancy?'), findsNothing);
  });

  testWidgets('a pill pack asks which pill', (tester) async {
    final h = await openApp(tester, data: grown());
    showPackMethodSheet(h.page, itemId: 'i1', start: today);
    await h.settle();
    await h.press('Progestogen-only pill');
    final use = h.me.contra!.uses.single;
    expect(use.method, MethodId.pillPop);
    expect(use.itemIds, ['i1']);
  });

  testWidgets('every sex note can be deleted', (tester) async {
    final data = grown().copyWith(logs: [log('2026-12-01').copyWith(intimacy: () => Intimacy.protected, note: () => 'kept')]);
    final h = await openApp(tester, data: data);
    await h.card(const SexSettings());
    await h.press('Delete all sex notes');
    await h.press('Delete');
    expect(h.data.logs.single.intimacy, isNull);
    expect(h.data.logs.single.note, 'kept');
  });

  testWidgets('fits 320 px at twice the text size, in Malayalam', (tester) async {
    final h = await openApp(
      tester,
      location: '/method',
      data: grown([copper]),
      prefs: const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml),
      size: const Size(320, 700),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    await h.tap(find.byType(LcButton).at(3));
    expect(tester.takeException(), isNull);
  });
}
