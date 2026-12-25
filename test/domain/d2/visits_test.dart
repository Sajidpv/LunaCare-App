/// "visits and contacts" of tests/unit/pregcare.test.ts and "insight figures" of ux.test.ts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/insights.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/ops.dart';
import 'package:lunacare/domain/visits.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';
const appointment = Plan(id: 'pv', profileId: 'p1', title: 'Appointment', start: '2026-12-24', end: '2026-12-24', kind: PlanKind.appointment);
const visit = Visit(id: 'v1', profileId: 'p1', date: '2026-12-01', said: 'rest', tests: [VisitTest(name: 'Scan', done: false)], planId: 'pv');

void main() {
  group('visits and contacts', () {
    test('builds tel links from digits only', () {
      expect(telHref('+91 (484) 23-45'), 'tel:+914842345');
      expect(telHref('12;phone-context=evil?x=1'), 'tel:121');
      expect(isPhone('108,,1234'), isFalse);
      expect(isPhone('()--'), isFalse);
    });

    test('keeps one linked appointment and removes it with the date', () {
      final made = linkedPlan([], null, (date: today, title: 'Appointment', profileId: 'p1'), () => 'n');
      expect(made.planId, 'n');
      final moved = linkedPlan([appointment], 'pv', (date: today, title: 'other', profileId: 'p1'), () => 'n').ops.single as Put;
      expect(moved.value, appointment.copyWith(start: today, end: today));
      final gone = linkedPlan([appointment], 'pv', null, () => 'n').ops.single as Remove;
      expect((gone.kind, gone.id), (Kind.plans, 'pv'));
    });

    test('shows the notice within 3 days, with open tests the day before', () {
      final d = sample().copyWith(plans: [appointment], visits: [visit]);
      expect(visitNotice(d, 'p1', '2026-12-20'), isNull);
      expect(visitNotice(d, 'p1', '2026-12-21'), (date: '2026-12-24', tests: false));
      expect(visitNotice(d, 'p1', '2026-12-23'), (date: '2026-12-24', tests: true));
      expect(searchVisits(d.visits, 'SCAN', true), hasLength(1));
      expect(searchVisits(d.visits, 'nothing', false), isEmpty);
    });
  });

  test('insight figures average and count only what was noted', () {
    final data = sample().copyWith(
      logs: [
        log('2026-09-01').copyWith(pain: () => 3, symptoms: [SymptomId.legPain], custom: () => ['Jaw ache'], energy: () => 1),
        log('2026-09-29').copyWith(pain: () => 1, custom: () => ['Jaw ache'], doses: const [Dose(itemId: 'i1', time: '09:00', skipped: true)]),
      ],
    );
    expect(lengths(data, profile).cycle.map((x) => x.value), [28, 29]);
    final pain = byCycleDay(data, profile, today, CycleRead.pain);
    expect((pain[0].day, pain[0].value, pain[0].count), (1, 2, 2));
    expect('${pain[0].value}', '2');
    expect(pain[1].value, isNull);
    expect(frequency(data, profile, '2026-10-01', FrequencyRead.symptoms)[0], (id: 'Jaw ache', value: 2));
    expect(energy(data, profile, '2026-10-01'), [(id: '1', value: 1)]);
    final last = habits(data, profile, '2026-09-29').last;
    expect((last.taken, last.skipped), (0, 1));
  });
}
