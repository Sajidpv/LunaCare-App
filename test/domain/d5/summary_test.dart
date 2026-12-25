/// The summary part of tests/unit/contra.test.ts. modes.test.ts and ux.test.ts have none of
/// their own on summary.ts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/domain/summary.dart';

import '../../helpers/sample.dart';

const today = '2026-12-22';

void main() {
  test('contraception and intimacy are left out of the summary unless ticked', () {
    final p = profile.copyWith(
      showIntimacy: true,
      hormonal: true,
      birthYear: () => 1995,
      contra: () => const Contra(uses: [MethodUse(id: 'pillPop', method: MethodId.pillPop, start: '2026-01-01')], show: true),
    );
    final data = sample().copyWith(
      profiles: [p],
      logs: [
        log('2026-09-02').copyWith(
          intimacy: () => Intimacy.unprotected,
          sex: () => const SexNote(broke: true),
          ec: () => EcKind.pill,
          effects: () => [EffectId.fever],
        ),
      ],
    );
    final off = doctorSummary(data, p, today, noExtras);
    expect(off.intimacy, isEmpty);
    expect(off.contra, isNull);
    final on = doctorSummary(data, p, today, noExtras.copyWith(intimacy: true, contra: true));
    expect(on.intimacy, hasLength(1));
    expect(on.contra!.uses, hasLength(1));
    expect(on.contra!.effects, hasLength(1));
  });
}
