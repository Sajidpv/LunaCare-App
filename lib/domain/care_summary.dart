/// The optional doctor-summary extras for visits, pregnancy and the ASHA log. Records only.
/// Port of src/lib/careSummary.ts.
library;

import 'package:equatable/equatable.dart';

import '../core/sort.dart';
import 'cycle/pregnancy.dart';
import 'models.dart';
import 'visits.dart';

class CareOptions extends Equatable {
  const CareOptions({this.visits = false, this.preg = false, this.moves = false, this.asha = false, this.hidden = const []});
  final bool visits;
  final bool preg;
  final bool moves;
  final bool asha;

  /// Visits she removed from the preview.
  final List<String> hidden;

  CareOptions copyWith({bool? visits, bool? preg, bool? moves, bool? asha, List<String>? hidden}) => CareOptions(
    visits: visits ?? this.visits,
    preg: preg ?? this.preg,
    moves: moves ?? this.moves,
    asha: asha ?? this.asha,
    hidden: hidden ?? this.hidden,
  );

  @override
  List<Object?> get props => [visits, preg, moves, asha, hidden];
}

/// `NO_CARE` in the web app.
const noCare = CareOptions();

class CareVisits extends Equatable {
  const CareVisits({required this.list, required this.tests, this.next, required this.asks});

  /// Up to 5, newest first.
  final List<Visit> list;

  /// Names of the tests still open.
  final List<String> tests;
  final ISODate? next;
  final List<String> asks;

  @override
  List<Object?> get props => [list, tests, next, asks];
}

class CarePregnancy extends Equatable {
  const CarePregnancy({required this.progress, required this.basis, required this.checks, required this.bleeding, required this.moves});
  final PregnancyProgress progress;
  final PregnancyBasis basis;
  final List<Plan> checks;
  final List<DayLog> bleeding;
  final List<MovementNote> moves;

  @override
  List<Object?> get props => [progress, basis, checks, bleeding, moves];
}

class CareSummary extends Equatable {
  const CareSummary({this.visits, this.preg, required this.asha});
  final CareVisits? visits;
  final CarePregnancy? preg;
  final List<AshaEntry> asha;

  @override
  List<Object?> get props => [visits, preg, asha];
}

CareSummary careSummary(AppData data, Profile profile, ISODate today, CareOptions options) {
  final visits = newestFirst(
    data.visits.where((r) => r.profileId == profile.id),
    (v) => v.date,
  ).where((v) => !options.hidden.contains(v.id)).take(5).toList();
  final pregnancy = profile.pregnancy;
  final progress = pregnancy != null ? pregnancyProgress(pregnancy, today) : null;

  CarePregnancy? preg;
  if (options.preg && profile.stage == Stage.pregnant && progress != null && progress.valid) {
    preg = CarePregnancy(
      progress: progress,
      basis: pregnancy!.basis,
      checks: stableSorted(
        data.plans.where((p) => p.profileId == profile.id && p.slot != null && (p.done ?? false) && p.start.compareTo(progress.lmp) >= 0),
        (a, b) => a.start.compareTo(b.start),
      ),
      bleeding: stableSorted(
        data.logs.where(
          (l) =>
              l.profileId == profile.id &&
              l.date.compareTo(progress.lmp) >= 0 &&
              l.date.compareTo(today) <= 0 &&
              ((l.flow != null && l.flow != Flow.none) || (l.pain ?? 0) != 0 || (l.soaking ?? false)),
        ),
        (a, b) => a.date.compareTo(b.date),
      ),
      moves: options.moves
          ? stableSorted(data.movements.where((m) => m.profileId == profile.id && m.date.compareTo(progress.lmp) >= 0), (a, b) {
              final byDate = a.date.compareTo(b.date);
              return byDate != 0 ? byDate : a.time.compareTo(b.time);
            })
          : const [],
    );
  }

  return CareSummary(
    visits: options.visits
        ? CareVisits(
            list: visits,
            tests: [
              for (final v in visits)
                for (final x in openTests(v)) x.name,
            ],
            next: nextVisit(data, profile.id, today)?.start,
            asks: [
              for (final a in asksFor(data, profile.id, AskList.doctor))
                if (!a.done) a.text,
            ],
          )
        : null,
    preg: preg,
    asha: options.asha ? newestFirst(data.ashaLog.where((r) => r.profileId == profile.id), (a) => a.date) : const [],
  );
}
