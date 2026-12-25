import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/routes.dart';
import 'package:lunacare/core/fonts.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/today/cards/for_you.dart';
import 'package:lunacare/features/today/cards/health_card.dart';
import 'package:lunacare/features/today/cards/health_part.dart';
import 'package:lunacare/features/today/cards/notices.dart';
import 'package:lunacare/features/today/cards/peri_today.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

Finder _text(String t) => find.text(t);

/// Today is another package: its cards are shown over another page here.
Future<void> _show(WidgetTester tester, Harness h, List<Widget> cards) async {
  final context = tester.element(find.byType(Scrollable).first);
  showDialog<void>(
    context: context,
    useSafeArea: false,
    builder: (context) => Material(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cards),
      ),
    ),
  );
  await h.settle();
}

AppData _data() => sample().copyWith(
  profiles: [profile.copyWith(peri: () => const Peri(on: true, since: '2026-01-01'))],
  items: const [KitItem(id: 'i1', profileId: 'p1', kind: ItemKind.medicine, name: 'Iron tablet', times: ['00:00'], when: Schedule.daily, stock: 2, lowAt: 5)],
);

void main() {
  testWidgets('two notices at most, and a dismissed one gives way to the next', (tester) async {
    final h = await openApp(tester, location: Routes.about, data: _data(), size: const Size(360, 1800));
    await _show(tester, h, const [Notices()]);
    expect(find.textContaining('Iron tablet'), findsNWidgets(2));
    await h.tap(_text('Dismiss').first);
    expect(h.data.profiles.single.dismissed.keys.single, 'med:i1:00:00');
    expect(find.textContaining('Iron tablet'), findsOneWidget);
  });

  testWidgets('health card opens, peri chips save today, For you has its row', (tester) async {
    final h = await openApp(tester, location: Routes.about, data: _data(), size: const Size(360, 2400));
    await _show(tester, h, const [HealthCard(), ForYou(), PeriToday()]);
    await h.tap(find.textContaining('Why'));
    expect(_text('What was checked'), findsOneWidget);
    expect(find.byKey(const Key('for-you')), findsOneWidget);
    await h.tap(_text('Hot flushes'));
    expect(h.data.logs.where((l) => l.date == '2026-12-22').single.symptoms, [SymptomId.hotFlush]);
  });

  testWidgets('urgent only shows nothing without a warning, and discreet hides a clear card', (tester) async {
    final h = await openApp(tester, location: Routes.about, data: sample(), prefs: const Prefs(onboarded: true, checkInAuto: false, discreet: true));
    await _show(tester, h, const [HealthCard(only: HealthPart.urgent), HealthCard()]);
    expect(find.textContaining('Why'), findsNothing);
  });

  testWidgets('no overflow at 320 px, 200% Malayalam', (tester) async {
    final h = await openApp(
      tester,
      location: Routes.about,
      data: _data(),
      prefs: const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml),
      size: const Size(320, 640),
      textScale: 2,
    );
    await _show(tester, h, const [Notices(), HealthCard(), ForYou(), PeriToday()]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pictures', (tester) async {
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    await tester.runAsync(FullFonts.load);
    final h = await openApp(tester, location: Routes.about, data: _data(), size: const Size(360, 1700));
    await _show(tester, h, const [Notices(), HealthCard(), ForYou(), PeriToday()]);
    await snapshot(tester, '$out/cards.png');
  });
}
