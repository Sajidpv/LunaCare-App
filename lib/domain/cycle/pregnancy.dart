/// Port of src/lib/cycle/pregnancy.ts.
library;

import 'package:equatable/equatable.dart';

import '../../core/dates.dart';
import '../models.dart';

class PregnancyProgress extends Equatable {
  const PregnancyProgress({
    required this.lmp,
    required this.dueDate,
    required this.ageDays,
    required this.week,
    required this.day,
    required this.valid,
    required this.contactHospital,
  });

  final ISODate lmp;
  final ISODate dueDate;
  final int ageDays;

  /// Completed weeks.
  final int week;

  /// 0–6.
  final int day;

  /// Age 0–301 days.
  final bool valid;

  /// Past 294 days.
  final bool contactHospital;

  @override
  List<Object?> get props => [lmp, dueDate, ageDays, week, day, valid, contactHospital];
}

PregnancyProgress pregnancyProgress(PregnancyInfo pregnancy, ISODate today) {
  final lmp = pregnancy.basis == PregnancyBasis.lmp ? pregnancy.date : addDays(pregnancy.date, -280);
  final ageDays = diffDays(today, lmp);
  return PregnancyProgress(
    lmp: lmp,
    dueDate: addDays(lmp, 280),
    ageDays: ageDays,
    week: (ageDays / 7).floor(),
    day: ageDays % 7,
    valid: ageDays >= 0 && ageDays <= 301,
    contactHospital: ageDays > 294,
  );
}

/// "Stop pregnancy mode": records the span so cycle calculations restart after it.
Profile stopPregnancy(Profile profile, ISODate today) {
  final pregnancy = profile.pregnancy;
  final from = pregnancy != null ? pregnancyProgress(pregnancy, today).lmp : today;
  // Whatever she used before is over; she is asked once which method she uses now.
  final contra = profile.contra?.copyWith(
    uses: [
      for (final u in profile.contra!.uses) u.end != null ? u : u.copyWith(end: () => from.compareTo(u.start) > 0 ? from : u.start),
    ],
  );
  return profile.copyWith(
    pregnancy: () => null,
    contra: () => contra,
    hormonal: contra != null ? false : null,
    stage: Stage.cycling,
    pastPregnancies: [...profile.pastPregnancies, PastPregnancy(from: from.compareTo(today) > 0 ? today : from, to: today)],
  );
}
