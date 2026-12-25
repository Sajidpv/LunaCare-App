/// How the symptoms are grouped, ordered and found. Choosing one never says anything back.
/// Port of src/lib/symptoms.ts.
library;

import '../core/dates.dart';
import '../core/sort.dart';
import 'models.dart';

enum SymGroup { pain, stomach, energy, heat, skin, urine }

const Map<SymGroup, List<SymptomId>> symptomGroups = {
  SymGroup.pain: [
    SymptomId.cramps,
    SymptomId.headache,
    SymptomId.backPain,
    SymptomId.legPain,
    SymptomId.breastTenderness,
    SymptomId.pelvicPain,
    SymptomId.jointPain,
    SymptomId.muscleAches,
  ],
  SymGroup.stomach: [
    SymptomId.bloating,
    SymptomId.nausea,
    SymptomId.diarrhoea,
    SymptomId.constipation,
    SymptomId.cravings,
    SymptomId.appetiteChange,
  ],
  SymGroup.energy: [SymptomId.tiredness, SymptomId.poorSleep, SymptomId.dizziness, SymptomId.brainFog],
  SymGroup.heat: [SymptomId.hotFlush, SymptomId.nightSweats, SymptomId.palpitations],
  SymGroup.skin: [SymptomId.acne, SymptomId.greasyHair, SymptomId.drySkin, SymptomId.hairThinning],
  SymGroup.urine: [
    SymptomId.dischargeChange,
    SymptomId.vaginalDryness,
    SymptomId.itching,
    SymptomId.painPeeing,
    SymptomId.peeOften,
    SymptomId.urineLeak,
    SymptomId.painfulSex,
  ],
};

/// Asked first while perimenopause notes are on.
const periFirst = [SymptomId.hotFlush, SymptomId.nightSweats, SymptomId.poorSleep, SymptomId.jointPain];

/// Painful sex is offered only where intimacy is.
List<SymptomId> offered(bool intimacy) => [for (final s in SymptomId.values) if (intimacy || s != SymptomId.painfulSex) s];

/// Up to 8 she used most in 90 days, filled from the first of the list.
List<SymptomId> shortList(List<DayLog> logs, ISODate today, bool peri, bool intimacy) {
  final since = addDays(today, -89);
  final recent = [for (final l in logs) if (l.date.compareTo(since) >= 0 && l.date.compareTo(today) <= 0) l];
  final all = offered(intimacy);
  final counted = [for (final id in all) (id, recent.where((l) => l.symptoms.contains(id)).length)];
  final used = stableSorted(counted.where((x) => x.$2 > 0), (a, b) => b.$2 - a.$2).map((x) => x.$1);
  final fill = peri ? [...periFirst, ...all] : all;
  return <SymptomId>{if (peri) ...periFirst, ...used, ...fill}.take(8).toList();
}

/// Lower case, trimmed, and as Unicode NFC would write it. Dart has no `normalize`, so only the
/// pairs that Malayalam keyboards can type apart are joined: ൊ ോ ൌ.
String fold(String text) => text
    .replaceAll('\u0D46\u0D3E', '\u0D4A')
    .replaceAll('\u0D47\u0D3E', '\u0D4B')
    .replaceAll('\u0D46\u0D57', '\u0D4C')
    .toLowerCase()
    .trim();

/// [words] are the label and the other words people use for it.
List<SymptomId> search(String text, List<SymptomId> list, List<String> Function(SymptomId id) words) {
  final wanted = fold(text);
  return [for (final id in list) if (words(id).any((w) => fold(w).contains(wanted))) id];
}
