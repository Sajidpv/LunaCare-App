/// Port of tests/unit/products.test.ts. Its older data and backups are in d3, its words in
/// words_test.dart.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/daily.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/ops.dart';
import 'package:lunacare/domain/products.dart';

import '../../helpers/sample.dart';

const today = '2026-10-10';

Profile adult({
  List<ProductId> using = const [ProductId.pad],
  Stage stage = Stage.cycling,
  int birthYear = 1995,
  CupInfo? cup,
  Map<ProductId, String>? supply,
  Map<String, String> dismissed = const {},
  List<PastPregnancy> past = const [],
}) => profile.copyWith(
  stage: stage,
  birthYear: () => birthYear,
  birthMonth: () => 1,
  products: () => Products(using: using, cup: cup, supply: supply),
  dismissed: dismissed,
  pastPregnancies: past,
);

final periods = [period('2026-09-05'), period('2026-10-03')]; // the last ends 7 October
AppData data([Profile? p]) => AppData(profiles: [p ?? adult()], periods: periods);

RoutineTick tick({ProductId? product, bool? out, bool? used, String? supplyId}) =>
    RoutineTick(id: 't1', profileId: 'p1', itemId: 'r1', date: today, time: '23:00', product: product, out: out, used: used, supplyId: supplyId);

const changeRow = RoutineItem(id: 'r1', profileId: 'p1', kind: RoutineKind.change, repeat: true, show: RoutineShow.period, order: 0);
AppData tracked(RoutineTick t) => data().copyWith(routines: [changeRow], ticks: [t]);

void main() {
  test('who sees the cup content is decided by the birth date first', () {
    Profile born(int year, int month, {bool? said}) => profile.copyWith(
      birthYear: () => year,
      birthMonth: () => month,
      products: said == null ? null : () => Products(using: const [], adult: said),
    );
    Profile answered(bool said) => profile.copyWith(
      products: () => Products(using: const [], adult: said),
    );
    expect(cupMode(born(2008, 11, said: true), today), CupMode.neutral);
    expect(cupMode(born(2008, 9), today), CupMode.full);
    expect(cupMode(profile, today), CupMode.neutral);
    expect(cupMode(answered(true), today), CupMode.full);
    expect(cupMode(answered(false), today), CupMode.neutral);
    expect(cupMode(adult(stage: Stage.firstPeriods), today), CupMode.neutral);
    expect(cupMode(adult(stage: Stage.pregnant), today), CupMode.off);
  });

  group('the cup card', () {
    bool shown(Profile p, [String day = today, AppData? d]) => cupCard(d ?? data(p), p, day);

    test('needs every condition', () {
      expect(shown(adult()), isTrue);
      expect(shown(adult(using: [ProductId.pad, ProductId.cup])), isFalse);
      expect(shown(adult(using: [ProductId.cloth])), isFalse);
      expect(shown(adult(birthYear: 2012)), isFalse);
      expect(shown(adult(), today, data().copyWith(periods: [periods[1]])), isFalse);
      expect(
        shown(
          adult(
            past: const [PastPregnancy(from: '2026-01-01', to: '2026-09-20')],
          ),
        ),
        isFalse,
      );
      expect(
        shown(
          adult(),
          today,
          data().copyWith(
            logs: const [DayLog(id: 'l', profileId: 'p1', date: today, soaking: true)],
          ),
        ),
        isFalse,
      );
      expect(shown(adult(dismissed: {'cupCard': 'never'})), isFalse);
    });

    test('shows from 1 to 7 days after the last period ended', () {
      expect(['2026-10-07', '2026-10-08', '2026-10-14', '2026-10-15'].map((d) => shown(adult(), d)), [false, true, true, false]);
    });

    test('comes back 180 days after the first "Not now" and never after the second', () {
      final once = cupLater(adult(), today);
      expect(once.dismissed['cupCard'], 'later:$today');
      final later = [period('2027-03-01'), period('2027-04-01')]; // ends 5 April
      expect(cupCard(data(once).copyWith(periods: later), once, '2027-04-07'), isFalse); // 179 days
      expect(cupCard(data(once).copyWith(periods: later), once, '2027-04-08'), isTrue); // 180 days
      expect(cupLater(once, today).dismissed['cupCard'], 'never');
    });
  });

  group('the timer', () {
    test('counts across midnight to 8 h for a tampon and 12 h for a cup', () {
      bool? at(ProductId product, String time) => inside(tracked(tick(product: product)), adult(), '2026-10-11', time)?.over;
      expect(
        [at(ProductId.tampon, '06:59'), at(ProductId.tampon, '07:00'), at(ProductId.cup, '10:59'), at(ProductId.cup, '11:00')],
        [false, true, false, true],
      );
    });

    test('stops when taken out and is not followed after 48 hours', () {
      final cup = tracked(tick(product: ProductId.cup));
      expect(inside(tracked(tick(product: ProductId.cup, out: true)), adult(), '2026-10-11', '12:00'), isNull);
      expect(inside(cup, adult(), '2026-10-12', '23:00'), isNull);
      expect(inside(cup, adult(), '2026-10-12', '22:59')?.over, isTrue);
    });
  });

  group('stock', () {
    KitItem supply(String id) => KitItem(id: id, profileId: 'p1', kind: ItemKind.supply, name: id, stock: 10);
    AppData base() => tracked(tick()).copyWith(
      ticks: [],
      items: [supply('pads'), supply('tampons')],
      profiles: [
        adult(using: [ProductId.pad, ProductId.tampon, ProductId.cup], supply: {ProductId.pad: 'pads', ProductId.tampon: 'tampons'}),
      ],
    );
    List<KitItem> returned(List<Op> ops) => [
      for (final o in ops)
        if (o case Put(value: final KitItem item)) item,
    ];
    List<String> stockAfter(RoutineTick t) => [for (final i in returned(addTick(base(), changeRow, t))) '${i.id}:${i.stock}'];

    test('takes from the product used, and nothing for a cup or for taking out', () {
      expect(stockAfter(tick(product: ProductId.pad)), ['pads:9']);
      expect(stockAfter(tick(product: ProductId.tampon)), ['tampons:9']);
      expect(stockAfter(tick(product: ProductId.cup)), isEmpty);
      expect(stockAfter(tick(product: ProductId.tampon, out: true)), isEmpty);
    });

    test("gives back to the original item even after the link changed, and to the row's item for old ticks", () {
      final changed = base().copyWith(routines: [changeRow.copyWith(supplyId: () => 'pads')]);
      List<String> back(RoutineTick t) => [
        for (final i in returned(removeTicks(changed, [t]))) i.id,
      ];
      expect(back(tick(used: true, supplyId: 'tampons')), ['tampons']);
      expect(back(tick(used: true)), ['pads']);
    });
  });

  group('boil and replacement', () {
    test('asks after a period until done, and again after the next one', () {
      final p = adult(using: [ProductId.cup]);
      expect(boilDue(data(p), p, '2026-10-06'), isFalse);
      expect(boilDue(data(p), p, '2026-10-07'), isTrue);
      final done = adult(
        using: [ProductId.cup],
        cup: const CupInfo(boiledOn: '2026-10-08'),
      );
      expect(boilDue(data(done), done, today), isFalse);
      expect(boilDue(data(done).copyWith(periods: [...periods, period('2026-11-01')]), done, '2026-11-08'), isTrue);
    });

    test('gives notice from 30 days before the date entered', () {
      expect([replaceSoon('2026-11-10', today), replaceSoon('2026-11-09', today)], [false, true]);
    });
  });
}
