/// The parts of the contra, products, pregcare, family, daily, ux, modes and bodysigns unit
/// tests that are about checking files.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/data/backup.dart';
import 'package:lunacare/data/validate.dart';
import 'package:lunacare/domain/models.dart';

import '../../helpers/sample.dart';
import 'support.dart';

Future<ParsedBackup> roundTrip(AppData data, {String? passphrase, Prefs prefs = const Prefs()}) async => parseBackup(
  await createBackup(data, prefs, exportedAt: exportedAt, passphrase: passphrase, iterations: 1000),
  today: today,
  passphrase: passphrase,
);

Profile using(MethodUse use) => profile.copyWith(contra: () => Contra(uses: [use], show: true));

MethodUse mk(MethodId method, [String start = '2026-01-01']) => MethodUse(id: method.name, method: method, start: start);

const pill = KitItem(
  id: 'pk',
  profileId: 'p1',
  kind: ItemKind.medicine,
  name: 'Pill',
  times: ['09:00'],
  when: Schedule.pack,
  purpose: Purpose.contraception,
  start: '2026-10-01',
  pack: Pack(type: PackType.p21),
);

const tick = RoutineTick(id: 't', profileId: 'p1', itemId: 'r1', date: today, time: '10:00');

List<TighteningRow> at(List<int> seconds) => [for (final s in seconds) TighteningRow(s: s * 1000, e: (s + 30) * 1000)];

AppData newRecords() => sample().copyWith(
  profiles: [
    profile.copyWith(
      stage: Stage.pregnant,
      pregnancy: () => const PregnancyInfo(basis: PregnancyBasis.lmp, date: '2026-06-01', startedOn: today),
      pregView: () => const PregView(baby: false),
      birthPlan: () => ['money'],
    ),
  ],
  plans: const [Plan(id: 'pv', profileId: 'p1', title: 'Appointment', start: '2026-12-24', end: '2026-12-24', kind: PlanKind.appointment)],
  movements: const [MovementNote(id: 'm1', profileId: 'p1', date: today, time: '10:00', minutes: 20, taps: 9)],
  tightenings: [
    TighteningRun(id: 'r1', profileId: 'p1', date: today, rows: at([0, 100]), alert: RunAlert.five),
  ],
  contacts: const [Contact(id: 'c1', profileId: 'p1', name: 'Suja', phone: '+91 98470 00000', role: ContactRole.asha)],
  visits: const [
    Visit(
      id: 'v1',
      profileId: 'p1',
      date: '2026-12-01',
      said: 'rest',
      tests: [VisitTest(name: 'Scan', done: false)],
      planId: 'pv',
    ),
  ],
  ashaLog: const [AshaEntry(id: 'a1', profileId: 'p1', date: today, contactId: 'c1', type: AshaType.call, planId: 'pv')],
  asks: const [AskItem(id: 'q1', profileId: 'p1', list: AskList.doctor, text: 'Ask this', done: false, order: 1)],
);

void main() {
  group('contraception', () {
    test('opens an old file, and hormonal: true without a method', () async {
      final d = sample().copyWith(profiles: [profile.copyWith(hormonal: true)]);
      final out = read(await roundTrip(d));
      expect(out.data.profiles.first.hormonal, isTrue);
      expect(out.data.profiles.first.contra, isNull);
    });

    test('round trips every new field', () async {
      final p = using(mk(MethodId.copper).copyWith(kind: () => MethodKind.cu380a, replaceBy: () => '2036-01-01', strings: () => true));
      final logs = [
        log('2026-09-02').copyWith(
          sex: () => const SexNote(by: [SexBy.condom, SexBy.method], broke: true),
          ec: () => EcKind.iud,
          effects: () => [EffectId.strings],
        ),
      ];
      final out = read(await roundTrip(sample().copyWith(profiles: [p], logs: logs)));
      expect(out.data.profiles, [p]);
      expect(out.data.logs, logs);
    });

    final bad = {
      'start': mk(MethodId.copper, '2027-01-01'),
      'end': mk(MethodId.copper).copyWith(end: () => '2025-01-01'),
      'replaceBy': mk(MethodId.copper).copyWith(replaceBy: () => '2050-01-01'),
      'kind': mk(MethodId.copper).copyWith(kind: () => MethodKind.antara),
      'shots': mk(MethodId.injection).copyWith(shots: () => ['2026-05-01', '2026-02-01']),
    };
    for (final MapEntry(key: name, value: use) in bad.entries) {
      test('names the bad field: $name', () async {
        final out = await roundTrip(sample().copyWith(profiles: [using(use)]));
        expect(field(out), 'profiles[0].contra.uses[0].$name');
      });
    }

    test('refuses two methods at once', () async {
      final p = profile.copyWith(contra: () => Contra(uses: [mk(MethodId.condom), mk(MethodId.copper)], show: true));
      expect(field(await roundTrip(sample().copyWith(profiles: [p]))), 'profiles[0].contra.uses');
    });
  });

  group('products', () {
    test('turns the single product into a list without guessing "other"', () {
      final parsed = validateProfile({
        ...profile.toJson(),
        'product': 'both',
        'dismissed': {'cup': '1'},
      }, today);
      final value = (parsed as Valid<Profile>).value;
      expect(value.products!.using, [ProductId.pad, ProductId.cup]);
      expect(value.dismissed, {'cup': '1', 'cupCard': 'never'});
      final other = validateProfile({...profile.toJson(), 'product': 'other'}, today) as Valid<Profile>;
      expect(other.value.products!.using, isEmpty);
      expect(badField(validateProfile({...profile.toJson(), 'product': 'leaf'}, today)), 'product');
    });

    test('refuses values outside the limits, naming the field', () {
      String? of(Map<String, Object?> products) => badField(validateProfile({...profile.toJson(), 'products': products}, today));
      expect(
        of({
          'using': ['cup'],
          'remindH': {'cup': 13},
        }),
        'products.remindH.cup',
      );
      expect(
        of({
          'using': ['tampon'],
          'remindH': {'tampon': 9},
        }),
        'products.remindH.tampon',
      );
      expect(
        of({
          'using': ['pad', 'pad'],
        }),
        'products.using',
      );
      expect(badField(validateRoutineTick({...tick.toJson(), 'amountMl': 101}, today)), 'amountMl');
    });

    test('keeps the new fields and remaps the links when added as new profiles', () async {
      final d = sample().copyWith(
        profiles: [
          profile.copyWith(
            products: () => const Products(using: [ProductId.pad], supply: {ProductId.pad: 'i2', ProductId.tampon: 'gone'}),
            peri: () => const Peri(on: true, since: '2026-01-01'),
            bodyNotes: () => const BodyNotes(mucus: true, basal: true),
          ),
        ],
        items: [
          ...sample().items,
          const KitItem(id: 'i2', profileId: 'p1', kind: ItemKind.supply, name: 'Pads', stock: 3),
        ],
        ticks: [tick.copyWith(product: () => ProductId.pad, used: () => true, supplyId: () => 'i2')],
        routines: const [RoutineItem(id: 'r1', profileId: 'p1', kind: RoutineKind.change, repeat: true, show: RoutineShow.period, order: 0)],
        logs: [
          sample().logs.first.copyWith(mucus: () => Mucus.wet, basal: () => true, tempC: () => 36.55, symptoms: [SymptomId.hotFlush]),
        ],
      );
      final parsed = read(await roundTrip(d));
      expect(parsed.data.profiles, d.profiles);
      expect(parsed.data.logs, d.logs);
      expect(parsed.data.ticks, d.ticks);
      final merged = addAsNewProfiles(const AppData(), d)!;
      final stock = merged.items.firstWhere((i) => i.name == 'Pads').id;
      expect(stock, isNot('i2'));
      expect(merged.profiles.first.products!.supply, {ProductId.pad: stock});
      expect(merged.ticks.first.supplyId, stock);
      expect(merged.ticks.first.itemId, merged.routines.first.id);
    });
  });

  group('the new records of pregnancy and care', () {
    test('round-trips plain and encrypted', () async {
      for (final pass in [null, 'correct horse battery']) {
        expect(read(await roundTrip(newRecords(), passphrase: pass)).data, newRecords());
      }
    });

    test('restores a file made before these records existed', () async {
      final file = jsonDecode(await createBackup(sample(), const Prefs(), exportedAt: 'x')) as Map;
      for (final k in ['movements', 'tightenings', 'contacts', 'visits', 'ashaLog', 'asks']) {
        (file['data'] as Map).remove(k);
      }
      expect(read(await parseBackup(jsonEncode(file), today: today)).data.visits, isEmpty);
    });

    test('keeps visit-plan and log-contact links with new ids, and drops dangling ones', () async {
      final merged = addAsNewProfiles(const AppData(), newRecords())!;
      expect(merged.visits.first.planId, merged.plans.first.id);
      expect(merged.visits.first.planId, isNot('pv'));
      expect(merged.ashaLog.first.contactId, merged.contacts.first.id);
      final result = read(await roundTrip(newRecords().copyWith(plans: [], contacts: [])));
      expect([result.data.visits.first.planId, result.data.ashaLog.first.planId, result.data.ashaLog.first.contactId], [null, null, null]);
    });

    test('refuses records outside the limits', () {
      Map<String, Object?> run(List<Map<String, Object?>> rows) => {'id': 'r', 'profileId': 'p', 'date': today, 'rows': rows};
      expect(
        badField(
          validateTightening(
            run([
              {'s': 5, 'e': 4},
            ]),
            today,
          ),
        ),
        'rows[0].e',
      );
      expect(
        badField(
          validateTightening(
            run([
              {'s': 5},
              {'s': 4},
            ]),
            today,
          ),
        ),
        'rows[1].s',
      );
      expect(badField(validateContact({'id': 'c', 'profileId': 'p', 'name': 'x', 'role': 'asha', 'phone': '12;ext=1'}, today)), 'phone');
      expect(badField(validateVisit({'id': 'v', 'profileId': 'p', 'date': '2026-12-23', 'tests': <Object?>[]}, today)), 'date');
    });

    test('round-trips the new medicine fields', () async {
      final full = pill.copyWith(
        purpose: () => Purpose.other,
        forText: () => 'Knee',
        prescriber: () => 'Dr X',
        start: () => today,
        end: () => '2027-01-21',
        when: () => Schedule.weekdays,
        pack: () => null,
        days: () => [1],
        food: () => FoodTiming.after,
        lowAt: () => 3,
      );
      expect(read(await roundTrip(sample().copyWith(items: [full]))).data.items, [full]);
    });
  });

  group('family', () {
    test('keeps the new fields', () async {
      final data = sample().copyWith(
        profiles: [
          profile.copyWith(
            relation: () => Relation.daughter,
            birthYear: () => 2015,
            birthMonth: () => 3,
            puberty: () => const Puberty(breast: '2025-02', hair: true, motherAge: 13, ready: [ReadyId.bag]),
          ),
        ],
        plans: [sample().plans.first.copyWith(family: () => true)],
      );
      expect(read(await roundTrip(data)).data, data);
    });

    test('refuses bad values', () async {
      final data = sample().copyWith(
        profiles: [profile.copyWith(puberty: () => const Puberty(breast: '2027-05'))],
      );
      expect(field(await roundTrip(data)), 'profiles[0].puberty.breast');
    });
  });

  test('daily list: backs up, restores old files and renews ids', () async {
    final data = sample().copyWith(
      items: [
        ...sample().items,
        const KitItem(id: 's1', profileId: 'p1', kind: ItemKind.supply, name: 'Pads', stock: 6),
      ],
      routines: const [RoutineItem(id: 'n1', profileId: 'p1', kind: RoutineKind.change, repeat: true, show: RoutineShow.period, order: 0, supplyId: 's1')],
      ticks: [tick.copyWith(itemId: 'n1')],
      checkins: const [
        CheckIn(id: 'w', profileId: 'p1', weekStart: '2026-12-21', signs: {SignId.acne: 2}),
      ],
      logs: [
        sample().logs.first.copyWith(
          doses: const [Dose(itemId: 'i1', time: '09:00', at: '09:10')],
        ),
      ],
    );
    expect(read(await roundTrip(data)).data, data);

    final old = jsonDecode(await createBackup(data, const Prefs(), exportedAt: exportedAt)) as Map;
    for (final k in ['checkins', 'routines', 'ticks']) {
      (old['data'] as Map).remove(k);
    }
    final opened = read(await parseBackup(jsonEncode(old), today: today)).data;
    expect([opened.routines, opened.ticks, opened.checkins], [isEmpty, isEmpty, isEmpty]);

    final merged = addAsNewProfiles(data, data)!;
    final item = merged.routines.firstWhere((r) => r.id == merged.ticks[1].itemId);
    expect(item.id, isNot('n1'));
    expect(item.supplyId, isNot('s1'));
    expect(merged.items.any((i) => i.id == item.supplyId), isTrue);
    expect(merged.logs[1].doses.single.itemId, merged.items[2].id);
  });

  test('carries symptoms, energy and settings', () async {
    final data = sample().copyWith(
      profiles: [
        profile.copyWith(
          products: () => const Products(using: [ProductId.cup]),
          customSymptoms: () => ['Jaw ache'],
          birthYear: () => 1999,
          birthMonth: () => 4,
          birthDay: () => 7,
        ),
      ],
      logs: [
        log('2026-09-02').copyWith(energy: () => 3, custom: () => ['Jaw ache'], symptoms: [SymptomId.dizziness, SymptomId.poorSleep]),
      ],
    );
    const prefs = Prefs(checkInAuto: false, lang: Lang.ml, tempUnit: TempUnit.f, activeProfileId: 'p1', onboarded: true);
    final parsed = read(await roundTrip(data, prefs: prefs));
    expect(parsed.data, data);
    expect(parsed.prefs, prefs);
  });

  test('a pill pack is refused without its pack or start date', () {
    expect(validateKitItem(pill.toJson(), today), isA<Valid<KitItem>>());
    expect(badField(validateKitItem(pill.copyWith(pack: () => null).toJson(), today)), 'pack');
    expect(badField(validateKitItem(pill.copyWith(start: () => null).toJson(), today)), 'start');
  });

  test('a check-in week starts on a Monday', () {
    const base = CheckIn(id: 'c', profileId: 'p1', weekStart: '2026-12-21');
    expect(validateCheckIn(base.toJson(), today), isA<Valid<CheckIn>>());
    expect(badField(validateCheckIn(base.copyWith(weekStart: '2026-12-22').toJson(), today)), 'weekStart');
  });

  test('validates the profile fields and accepts their absence', () {
    expect(validateProfile(profile.toJson(), today), isA<Valid<Profile>>());
    expect(
      badField(
        validateProfile({
          ...profile.toJson(),
          'daily': {'hidden': 1},
        }, today),
      ),
      'daily.hidden',
    );
  });

  test('a routine item shows daily, in a period or on weekdays', () {
    const item = RoutineItem(id: 'r', profileId: 'p1', kind: RoutineKind.water, repeat: true, show: RoutineShow.weekdays([0, 6]), order: 0);
    expect((validateRoutineItem(item.toJson(), today) as Valid<RoutineItem>).value, item);
    expect(badField(validateRoutineItem({...item.toJson(), 'show': 'weekly'}, today)), 'show');
    expect(
      badField(
        validateRoutineItem({
          ...item.toJson(),
          'show': [7],
        }, today),
      ),
      'show[0]',
    );
  });
}
