/// Package U6: Kit.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/kit/change_sheet.dart';
import 'package:lunacare/features/kit/kit_page.dart';
import 'package:lunacare/features/kit/kit_products.dart';
import 'package:lunacare/features/kit/kit_view_model.dart';
import 'package:lunacare/features/kit/pack.dart';
import 'package:lunacare/ui/controls.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const ready = Prefs(onboarded: true, checkInAuto: false);
const tall = Size(360, 5000);

const change = RoutineItem(id: 'r', profileId: 'p1', kind: RoutineKind.change, repeat: true, show: RoutineShow.period, order: 0);
const pads = KitItem(id: 's1', profileId: 'p1', kind: ItemKind.supply, name: 'Pads', stock: 3, lowAt: 2);
const pill = KitItem(
  id: 'm4',
  profileId: 'p1',
  kind: ItemKind.medicine,
  name: 'Pill',
  times: ['21:00'],
  when: Schedule.pack,
  purpose: Purpose.contraception,
  pack: Pack(type: PackType.p21),
  start: '2026-12-10',
);

AppData kit({List<ProductId> using = const [ProductId.pad, ProductId.cup], List<KitItem> more = const []}) {
  final base = sample();
  return base.copyWith(
    profiles: [profile.copyWith(products: () => Products(using: using))],
    items: [...base.items, pads, ...more],
    routines: const [change],
  );
}

Finder field(String label) => find.descendant(of: find.byWidgetPredicate((w) => w is LcField && w.label == label), matching: find.byType(EditableText));

Finder button(String label) => find.byWidgetPredicate((w) => w is LcButton && (w.label == label || w.text == label));

void main() {
  testWidgets('what Kit shows for the sample, and a supply counted down with Undo', (tester) async {
    final h = await openApp(tester, location: '/kit', data: kit(), prefs: ready, size: tall);
    expect(find.byType(KitPage), findsOneWidget);
    expect(find.text('Doctor visits'), findsOneWidget);
    expect(find.text('Iron tablet'), findsNWidgets(2));
    expect(find.text('3 left'), findsOneWidget);
    expect(find.text('₹240'), findsNothing);
    int stock() => h.data.items.firstWhere((i) => i.id == 's1').stock!;
    await h.tap(button('One less Pads'));
    expect(stock(), 2);
    expect(find.textContaining('Pads. Running low'), findsOneWidget);
    await h.tap(find.text('Undo'));
    expect(stock(), 3);
  });

  testWidgets('a dose is ticked, and unticked', (tester) async {
    final h = await openApp(tester, location: '/kit', data: kit(), prefs: ready, size: tall);
    List<Dose> doses() => h.data.logs.where((l) => l.date == '2026-12-22').firstOrNull?.doses ?? const [];
    final check = find.bySemanticsLabel('Mark Iron tablet done');
    await h.tap(check);
    expect(doses().single.skipped, isNull);
    await h.tap(check);
    expect(doses(), isEmpty);
    await h.tap(button('Skip Iron tablet'));
    expect(doses().single.skipped, isTrue);
  });

  testWidgets('a medicine is added from the sheet', (tester) async {
    final h = await openApp(tester, location: '/kit', data: kit(), prefs: ready, size: tall);
    await h.tap(button('Add medicine'));
    await tester.enterText(field('Name'), 'Folic acid');
    await tester.enterText(field('In stock (optional)'), '12');
    await h.settle();
    await h.tap(button('Save'));
    final saved = h.data.items.firstWhere((i) => i.name == 'Folic acid');
    expect(
      [saved.kind, saved.when, saved.times, saved.stock],
      [
        ItemKind.medicine,
        Schedule.daily,
        ['09:00'],
        12,
      ],
    );
  });

  testWidgets('a purchase is added, a wrong amount is refused, and it can be removed', (tester) async {
    final h = await openApp(tester, location: '/kit', data: kit(), prefs: ready, size: tall);
    await h.tap(button('Add purchase'));
    await tester.enterText(field('What you bought'), 'Cup');
    await tester.enterText(field('Amount (₹)'), 'abc');
    await h.settle();
    final before = h.data.purchases.length;
    await h.tap(button('Save'));
    expect(h.data.purchases.length, before);
    await tester.enterText(field('Amount (₹)'), '240.50');
    await h.settle();
    await h.tap(button('Save'));
    expect(h.data.purchases.singleWhere((p) => p.label == 'Cup').paise, 24050);
    await h.tap(button('Delete Cup'));
    expect(h.data.purchases.where((p) => p.label == 'Cup'), isEmpty);
  });

  testWidgets('yesterday\'s pill, missed, is said once', (tester) async {
    final h = await openApp(
      tester,
      location: '/kit',
      data: kit(more: [pill]),
      prefs: ready,
      size: tall,
    );
    expect(find.text('Day 13 of 28'), findsOneWidget);
    await h.tap(button('I missed it'));
    expect(find.byKey(const Key('unmarked-m4')), findsNothing);
    expect(h.data.logs.firstWhere((l) => l.date == '2026-12-21').doses.single.skipped, isTrue);
    expect(find.descendant(of: find.byType(PackNotices), matching: find.byType(Text)), findsOneWidget);
  });

  testWidgets('what I use: a reminder switched on is kept', (tester) async {
    final h = await openApp(tester, location: '/kit', data: kit(), prefs: ready, size: tall);
    await h.tap(button('Edit: What I use'));
    await h.tap(find.descendant(of: find.byKey(const ValueKey(ProductId.pad)).last, matching: find.text('Pad')).first);
    await h.tap(find.byType(LcSwitch));
    await h.tap(button('Save'));
    expect(h.data.profiles.single.products!.remindH, {ProductId.pad: 6});
  });

  testWidgets('with two products, the change sheet records one and offers Edit', (tester) async {
    final h = await openApp(tester, location: '/kit', data: kit(), prefs: ready, size: tall);
    unawaited(showChangeSheet(tester.element(find.byType(KitProducts))));
    await h.settle();
    await h.tap(find.text('Pad changed'));
    expect(h.data.ticks.single.product, ProductId.pad);
    expect(h.data.items.firstWhere((i) => i.id == 's1').stock, 3);
    await h.tap(find.text('Edit').last);
    expect(find.text('Edit Changed'), findsOneWidget);
  });

  for (final discreet in const [false, true]) {
    testWidgets('no overflow at 320 px, ${discreet ? 'discreet' : 'Malayalam at 200%'}', (tester) async {
      final h = await openApp(
        tester,
        location: '/kit',
        data: kit(more: [pill]),
        prefs: Prefs(onboarded: true, checkInAuto: false, discreet: discreet, lang: discreet ? Lang.en : Lang.ml),
        size: const Size(320, 9000),
        textScale: discreet ? 1 : 2,
      );
      expect(tester.takeException(), isNull);
      for (final finder in [find.text(discreet ? 'Add medicine' : 'മരുന്ന് ചേർക്കുക'), find.text(discreet ? 'Edit' : 'മാറ്റുക').first]) {
        await h.tap(finder);
        expect(tester.takeException(), isNull);
        Navigator.of(tester.element(find.byType(KitPage, skipOffstage: false)), rootNavigator: true).pop();
        await h.settle();
      }
    });
  }

  test('the form asks for what a schedule needs', () {
    const form = ItemForm(name: 'x');
    bool ok(ItemForm f) => f.valid(ItemKind.medicine, '2026-12-22');
    expect(ok(form), isTrue);
    expect(ok(form.copyWith(times: [''])), isFalse);
    expect(ok(form.copyWith(times: [''], when: Schedule.asNeeded)), isTrue);
    expect(ok(form.copyWith(when: Schedule.weekdays)), isFalse);
    expect(ok(form.copyWith(when: Schedule.interval, every: '1')), isFalse);
    expect(ok(form.copyWith(when: Schedule.pack)), isFalse);
    expect(ok(form.copyWith(start: '2026-12-10', end: '2026-12-01')), isFalse);
    expect(countOf('100001'), isNull);
  });
}
