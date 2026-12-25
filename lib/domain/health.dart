/// A summary of the doctor flags (flags.dart) and the pregnancy warnings. It adds no rule of
/// its own and never says that anyone is well: it only knows what was logged.
/// Port of src/lib/health.ts.
library;

import 'package:equatable/equatable.dart';

import 'cycle/common.dart';
import 'cycle/flags.dart';
import 'cycle/method.dart';
import 'cycle/pregnancy.dart';
import 'first_period.dart';
import 'models.dart';
import 'pregnancy/weeks.dart';

/// In order, the least urgent first.
enum HealthLevel { unknown, clear, mention, soon, now }

/// Every [FlagId] under the same name, and the four of its own.
enum ReasonId {
  cycleLength,
  variation,
  noPeriod,
  longBleeding,
  soaking,
  severePain,
  spotting,
  pregnancyBleeding,
  afterTwelve,
  strings,
  coilSigns,
  ectopic,
  bleedAfterSex,
  chhayaLate,
  device,
  past41,
  past42,
  tightenings,
  firstDoctor,
}

class Reason extends Equatable {
  const Reason({required this.id, required this.level, required this.dates, this.range});

  final ReasonId id;
  final FlagLevel level;

  /// The entries behind it.
  final List<ISODate> dates;

  /// Shortest and longest cycle, for the variation rule.
  final (int, int)? range;

  @override
  List<Object?> get props => [id, level, dates, range];
}

final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// The rules that apply to this person.
List<ReasonId> checkedRules(Profile profile) {
  if (profile.stage == Stage.pregnant) {
    return const [
      ReasonId.pregnancyBleeding,
      ReasonId.tightenings,
      ReasonId.past41,
      ReasonId.longBleeding,
      ReasonId.soaking,
      ReasonId.severePain,
    ];
  }
  final peri = (profile.peri?.on ?? false) && profile.stage == Stage.cycling;
  final list = [
    if (peri) ReasonId.afterTwelve,
    if (!profile.hormonal) ...[
      if (!peri) ...[ReasonId.cycleLength, if (profile.stage == Stage.cycling) ReasonId.variation],
      ReasonId.noPeriod,
    ],
    ReasonId.longBleeding,
    ReasonId.soaking,
    ReasonId.severePain,
    ReasonId.spotting,
  ];
  return methodRules(profile, list);
}

({HealthLevel level, List<Reason> reasons}) health(AppData data, Profile profile, ISODate today) {
  final reasons = <Reason>[];
  for (final f in flags(profile, data.periods, data.logs, today)) {
    (int, int)? range;
    if (f.id == FlagId.variation) {
      final [a, b] = f.signature.split('-').map(int.parse).toList();
      range = (a, b);
    }
    reasons.add(
      Reason(
        id: ReasonId.values.byName(f.id.name),
        level: f.level,
        dates: f.signature.split(',').where(_date.hasMatch).toList(),
        range: range,
      ),
    );
  }
  final mine = data.periods.where((p) => p.profileId == profile.id).toList();
  final logs = data.logs.where((l) => l.profileId == profile.id).toList();

  if (profile.stage == Stage.pregnant) {
    final progress = profile.pregnancy != null ? pregnancyProgress(profile.pregnancy!, today) : null;
    if (progress != null && progress.contactHospital) {
      reasons.add(const Reason(id: ReasonId.past42, level: FlagLevel.now, dates: []));
    } else if (progress != null && progress.valid && progress.ageDays >= past41Days) {
      reasons.add(const Reason(id: ReasonId.past41, level: FlagLevel.soon, dates: []));
    }
    if (data.tightenings.any((x) => x.profileId == profile.id && x.date == today && x.alert != null)) {
      reasons.add(Reason(id: ReasonId.tightenings, level: FlagLevel.now, dates: [today]));
    }
  }
  if (profile.stage == Stage.firstPeriods && periodsSinceRestart(mine, profile).isEmpty && outlook(profile, today).doctor.isNotEmpty) {
    reasons.add(const Reason(id: ReasonId.firstDoctor, level: FlagLevel.mention, dates: []));
  }

  final enough = profile.stage == Stage.pregnant ? logs.isNotEmpty : periodsSinceRestart(mine, profile).length >= 2;
  var level = enough ? HealthLevel.clear : HealthLevel.unknown;
  for (final r in reasons) {
    final its = HealthLevel.values.byName(r.level.name);
    if (its.index > level.index) level = its;
  }
  return (level: level, reasons: reasons);
}
