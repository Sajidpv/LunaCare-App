/// One event, checked against every profile. Port of src/lib/family.ts.
library;

import 'package:equatable/equatable.dart';

import 'age.dart';
import 'cycle/clash.dart';
import 'cycle/common.dart';
import 'first_period.dart';
import 'models.dart';

sealed class FamilyRow extends Equatable {
  const FamilyRow(this.profile);
  final Profile profile;
}

class PregnantRow extends FamilyRow {
  const PregnantRow(super.profile);
  @override
  List<Object?> get props => [profile];
}

class FirstRow extends FamilyRow {
  const FirstRow(super.profile, {required this.outlook, required this.carry});
  final Outlook outlook;
  final bool carry;
  @override
  List<Object?> get props => [profile, outlook, carry];
}

enum PackAdvice { pads, few }

class ClashRow extends FamilyRow {
  const ClashRow(super.profile, {required this.clash, this.pack});
  final Clash clash;
  final PackAdvice? pack;
  @override
  List<Object?> get props => [profile, clash, pack];
}

/// True for a girl who has no period logged yet.
bool awaitingFirst(AppData data, Profile profile) =>
    profile.stage == Stage.firstPeriods && periodsSinceRestart(data.periods.where((p) => p.profileId == profile.id), profile).isEmpty;

List<FamilyRow> familyCheck(AppData data, ({ISODate start, ISODate end}) event, ISODate today) => [
  for (final profile in data.profiles) _row(data, profile, event, today),
];

FamilyRow _row(AppData data, Profile profile, ({ISODate start, ISODate end}) event, ISODate today) {
  if (profile.stage == Stage.pregnant) return PregnantRow(profile);
  if (awaitingFirst(data, profile)) {
    return FirstRow(profile, outlook: outlook(profile, today), carry: couldStart(profile, event.start, event.end, today));
  }
  final result = clash(event, data.periods.where((p) => p.profileId == profile.id).toList(), profile, today);
  final pack = switch (result.result) {
    ClashResult.likely => PackAdvice.pads,
    ClashResult.possible => PackAdvice.few,
    _ => null,
  };
  return ClashRow(profile, clash: result, pack: pack);
}

/// Whether to remind that an adult's data is added only with their knowledge.
bool isOtherAdult(Profile profile, ISODate today) {
  final relation = profile.relation;
  if (relation == Relation.me || isMinor(profile, today)) return false;
  if (profile.birthYear != null) return true;
  return const [Relation.wife, Relation.mother, Relation.sister, Relation.other].contains(relation);
}
