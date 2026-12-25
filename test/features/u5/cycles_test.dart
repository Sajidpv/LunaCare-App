/// Package U5: the Cycles page.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/session.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/ops.dart';
import 'package:lunacare/features/cycles/basal.dart';
import 'package:lunacare/features/cycles/changes.dart';
import 'package:lunacare/features/cycles/cycles_page.dart';
import 'package:lunacare/features/cycles/cycles_view_model.dart';
import 'package:lunacare/features/cycles/insights.dart';
import 'package:lunacare/features/cycles/insights_view_model.dart';
import 'package:lunacare/features/cycles/product_chart.dart';
import 'package:lunacare/features/shared/line_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const ready = Prefs(onboarded: true, checkInAuto: false);
const today = '2026-12-22';

/// Forty days of notes: temperatures, mucus, symptoms, weight and leave.
AppData rich({bool peri = true}) {
  final base = sample();
  return base.copyWith(
    profiles: [
      profile.copyWith(
        peri: () => peri ? const Peri(on: true, since: '2026-01-01') : null,
        bodyNotes: () => const BodyNotes(mucus: true, basal: true),
      ),
    ],
    logs: [
      for (var n = 39; n >= 0; n--)
        log(addDays(today, -n)).copyWith(
          symptoms: SymptomId.values.take(n % 10 + 1).toList(),
          moods: [MoodId.values[n % 3]],
          tempC: () => 36.4 + (n % 5) / 10,
          basal: () => true,
          mucus: () => n % 4 == 0 ? Mucus.wet : null,
          weightKg: () => n % 7 == 0 ? 55 : null,
          leave: () => n == 2
              ? Leave.half
              : n == 30
              ? Leave.full
              : null,
        ),
    ],
  );
}

Finder chart(String id) => find.byKey(Key('chart-$id'));

void main() {
  testWidgets('what her cycles usually are, and the charts of the sample', (tester) async {
    await openApp(tester, location: '/cycles', data: sample(), prefs: ready, size: const Size(360, 6000));
    expect(find.byType(CyclesPage), findsOneWidget);
    expect(find.textContaining('Usually '), findsWidgets, reason: tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).take(12).join(' | '));
    expect(find.text('Usually 28 days'), findsOneWidget);
    expect(find.textContaining('Shortest 28, longest 29'), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('What you log most'), findsOneWidget);
    expect(find.text('Make a doctor summary'), findsOneWidget);
    expect(find.byType(Changes), findsNothing);
    expect(find.byType(Basal), findsNothing);
    expect(find.byType(ProductChart), findsNothing);
  });

  testWidgets('nothing logged: only the empty words', (tester) async {
    await openApp(
      tester,
      location: '/cycles',
      data: sample().copyWith(periods: [], logs: []),
      prefs: ready,
      size: const Size(360, 6000),
    );
    expect(find.textContaining('Usually'), findsNothing);
    expect(find.descendant(of: find.byType(Insights), matching: find.text('Average cycle')), findsNothing);
  });

  testWidgets('a row of the weave opens that period', (tester) async {
    final h = await openApp(tester, location: '/cycles', data: sample(), prefs: ready, size: const Size(360, 6000));
    await h.tap(find.bySemanticsLabel(RegExp('1 September')).first);
    expect(find.text('Edit period'), findsOneWidget);
  });

  testWidgets('temperature, weight, leave, changes and the waking chart', (tester) async {
    final h = await openApp(tester, location: '/cycles', data: rich(), prefs: ready, size: const Size(360, 20000));
    expect(find.byType(Changes), findsOneWidget);
    expect(find.byType(Basal), findsOneWidget);
    expect(find.byType(LineChart), findsNWidgets(2));
    expect(find.text('Leave days'), findsOneWidget);
    expect(find.text('1.5 this year'), findsOneWidget);
    expect(find.text('December: 0.5'), findsOneWidget);
    expect(find.text('November: 1'), findsOneWidget);
    // The table in place of the line, and back.
    final temp = find.byType(LineChart).first;
    await h.tap(find.descendant(of: temp, matching: find.text('Show as table')));
    expect(find.descendant(of: temp, matching: find.text('36.4')), findsWidgets);
    await h.tap(find.descendant(of: temp, matching: find.text('Show as chart')));
    expect(find.descendant(of: temp, matching: find.text('36.4')), findsNothing);
  });

  testWidgets('long lists open with Show all', (tester) async {
    final h = await openApp(tester, location: '/cycles', data: rich(), prefs: ready, size: const Size(360, 20000));
    Finder rank(String text) => find.descendant(of: chart('symptoms'), matching: find.text(text));
    final before = tester.getSize(chart('symptoms')).height;
    await h.tap(rank('Show all'));
    expect(rank('Show less'), findsOneWidget);
    expect(tester.getSize(chart('symptoms')).height, greaterThan(before));
  });

  testWidgets('pregnancy shows the week and no cycle charts', (tester) async {
    final data = withProfile(
      (p) => p.copyWith(
        stage: Stage.pregnant,
        pregnancy: () => const PregnancyInfo(basis: PregnancyBasis.lmp, date: '2026-09-01', startedOn: '2026-10-01'),
      ),
    );
    await openApp(tester, location: '/cycles', data: data, prefs: ready, size: const Size(360, 6000));
    expect(chart('pregnancy'), findsOneWidget);
    expect(chart('cycle'), findsNothing);
    expect(chart('pain'), findsNothing);
  });

  testWidgets('changes per period day, for a product logged in two periods', (tester) async {
    final data = sample().copyWith(
      routines: const [RoutineItem(id: 'r', profileId: 'p1', kind: RoutineKind.change, repeat: true, show: RoutineShow.period, order: 0)],
      ticks: [
        for (final (i, date) in ['2026-09-01', '2026-09-01', '2026-09-29', '2026-09-30'].indexed)
          RoutineTick(id: 't$i', profileId: 'p1', itemId: 'r', date: date, time: '09:00', product: ProductId.pad),
      ],
    );
    await openApp(tester, location: '/cycles', data: data, prefs: ready, size: const Size(360, 8000));
    expect(chart('changes-pad'), findsOneWidget);
    expect(chart('changes-cup'), findsNothing);
  });

  for (final path in ['ml 200%', 'discreet']) {
    testWidgets('no overflow at 320 px, $path', (tester) async {
      final discreet = path == 'discreet';
      await openApp(
        tester,
        location: '/cycles',
        data: rich(),
        prefs: discreet ? const Prefs(onboarded: true, checkInAuto: false, discreet: true) : const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml),
        size: const Size(320, 40000),
        textScale: discreet ? 1 : 2,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the view models keep her choice through a change and count only what was noted', (tester) async {
    final h = await openApp(tester, location: '/cycles', data: rich(), prefs: ready, size: const Size(360, 20000));
    final context = tester.element(find.byType(Insights));
    final page = context.read<CyclesViewModel>();
    page.togglePatterns();
    await tester.runAsync(() => h.store.commit([Put(log(today).copyWith(weightKg: () => 57))]));
    await h.settle();
    expect(page.state.allPatterns, isTrue);
    expect(page.state.weights.last.value, 57);
    final insights = InsightsViewModel(context.read<SessionCubit>());
    expect(insights.state.pregnant, isFalse);
    expect(insights.state.week, isNull);
    expect(insights.state.signs, isNull);
    await tester.runAsync(insights.close);
  });
}
