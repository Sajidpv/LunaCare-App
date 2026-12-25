/// Facts for the doctor summary. Records only: nothing here judges or diagnoses.
/// Port of src/lib/summary.ts.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';

import '../core/dates.dart';
import '../core/sort.dart';
import 'age.dart';
import 'bodysigns.dart';
import 'changes.dart';
import 'cycle/common.dart';
import 'cycle/estimate.dart';
import 'cycle/flags.dart';
import 'insights.dart';
import 'models.dart';

class SummaryOptions extends Equatable {
  const SummaryOptions({
    this.measures = false,
    this.notes = false,
    this.intimacy = false,
    this.list = false,
    this.signs = false,
    this.signWeight = false,
    this.signWaist = false,
    this.pill = false,
    this.peri = false,
    this.cup = false,
    this.contra = false,
  });

  final bool measures;
  final bool notes;
  final bool intimacy;
  final bool list;
  final bool signs;
  final bool signWeight;
  final bool signWaist;

  /// The pill pack is left out unless she ticks it.
  final bool pill;
  final bool peri;
  final bool cup;
  final bool contra;

  SummaryOptions copyWith({
    bool? measures,
    bool? notes,
    bool? intimacy,
    bool? list,
    bool? signs,
    bool? signWeight,
    bool? signWaist,
    bool? pill,
    bool? peri,
    bool? cup,
    bool? contra,
  }) => SummaryOptions(
    measures: measures ?? this.measures,
    notes: notes ?? this.notes,
    intimacy: intimacy ?? this.intimacy,
    list: list ?? this.list,
    signs: signs ?? this.signs,
    signWeight: signWeight ?? this.signWeight,
    signWaist: signWaist ?? this.signWaist,
    pill: pill ?? this.pill,
    peri: peri ?? this.peri,
    cup: cup ?? this.cup,
    contra: contra ?? this.contra,
  );

  @override
  List<Object?> get props => [measures, notes, intimacy, list, signs, signWeight, signWaist, pill, peri, cup, contra];
}

/// `NO_EXTRAS` in the web app.
const noExtras = SummaryOptions();

/// One entry of a day.
typedef Dated<T> = ({ISODate date, T value});

class CycleRow extends Equatable {
  const CycleRow({required this.start, this.length, this.bleeding, this.flow, this.pain});
  final ISODate start;
  final int? length;
  final int? bleeding;
  final Flow? flow;
  final int? pain;

  @override
  List<Object?> get props => [start, length, bleeding, flow, pain];
}

typedef SexEntry = ({Intimacy? intimacy, bool? broke, EcKind? ec});

class SummaryContra extends Equatable {
  const SummaryContra({required this.uses, required this.effects});
  final List<MethodUse> uses;
  final List<Dated<List<EffectId>>> effects;

  @override
  List<Object?> get props => [uses, effects];
}

class ListedMedicine extends Equatable {
  const ListedMedicine({required this.name, required this.times});
  final String name;
  final List<String> times;

  @override
  List<Object?> get props => [name, times];
}

/// What the daily list recorded in 90 days.
class Listed extends Equatable {
  const Listed({required this.exercise, required this.medicines});

  /// Minutes.
  final int exercise;
  final List<ListedMedicine> medicines;

  @override
  List<Object?> get props => [exercise, medicines];
}

class SignLevel extends Equatable {
  const SignLevel({required this.sign, required this.latest, required this.highest, this.first});
  final SignId sign;
  final int latest;
  final int highest;

  /// The week it was first noted above 0.
  final ISODate? first;

  @override
  List<Object?> get props => [sign, latest, highest, first];
}

class SummarySigns extends Equatable {
  const SummarySigns({
    required this.teen,
    required this.facts,
    required this.levels,
    this.sleep,
    this.movement,
    required this.weight,
    required this.waist,
    this.told,
  });

  final bool teen;
  final CycleFacts facts;
  final List<SignLevel> levels;
  final num? sleep;
  final num? movement;
  final List<Dated<num>> weight;
  final List<Dated<num>> waist;
  final Told? told;

  @override
  List<Object?> get props => [teen, facts, levels, sleep, movement, weight, waist, told];
}

class DoctorSummary extends Equatable {
  const DoctorSummary({
    this.lastStart,
    required this.rows,
    this.range,
    required this.symptoms,
    required this.medicines,
    required this.mucus,
    required this.basal,
    required this.cupTotals,
    this.peri,
    required this.temps,
    required this.weights,
    required this.notes,
    required this.intimacy,
    this.contra,
    required this.flags,
    this.listed,
    this.signs,
    required this.since,
  });

  final ISODate? lastStart;
  final List<CycleRow> rows;

  /// Shortest and longest of the cycle lengths.
  final ({int min, int max})? range;

  /// The stored name of a symptom, or one in her own words.
  final List<({String symptom, int days})> symptoms;
  final List<KitItem> medicines;
  final List<Dated<Mucus>> mucus;
  final bool basal;

  /// Millilitres of each day.
  final List<Dated<int>> cupTotals;
  final PeriChanges? peri;
  final List<Dated<num>> temps;
  final List<Dated<num>> weights;
  final List<Dated<String>> notes;
  final List<Dated<SexEntry>> intimacy;
  final SummaryContra? contra;
  final List<Flag> flags;
  final Listed? listed;
  final SummarySigns? signs;

  /// Days covered, for headings.
  final ISODate since;

  @override
  List<Object?> get props => [
    lastStart,
    rows,
    range,
    symptoms,
    medicines,
    mucus,
    basal,
    cupTotals,
    peri,
    temps,
    weights,
    notes,
    intimacy,
    contra,
    flags,
    listed,
    signs,
    since,
  ];
}

List<T> _lastOf<T>(List<T> list, int n) => list.length > n ? list.sublist(list.length - n) : list;

DoctorSummary doctorSummary(AppData data, Profile profile, ISODate today, SummaryOptions options) {
  final periods = byStart(data.periods.where((p) => p.profileId == profile.id && p.start.compareTo(today) <= 0));
  final logs = stableSorted(
    data.logs.where((l) => l.profileId == profile.id && l.date.compareTo(today) <= 0),
    (a, b) => a.date.compareTo(b.date),
  );
  final p = periodLength(periods, profile);
  final first = max(0, periods.length - 6);

  final rows = <CycleRow>[];
  for (var i = first; i < periods.length; i++) {
    final period = periods[i];
    final next = i + 1 < periods.length ? periods[i + 1] : null;
    final inCycle = logs.where((l) => l.date.compareTo(period.start) >= 0 && (next == null || l.date.compareTo(next.start) < 0)).toList();
    final flows = [for (final l in inCycle) if (l.flow != null && l.flow != Flow.none) l.flow!.index];
    final pains = [for (final l in inCycle) ?l.pain];
    final end = period.end ?? period.bleedThrough;
    final gap = next != null && !touchesPregnancy(period.start, next.start, profile.pastPregnancies);
    rows.add(
      CycleRow(
        start: period.start,
        length: gap ? diffDays(next.start, period.start) : null,
        bleeding: end != null
            ? diffDays(end, period.start) + 1
            : next != null
            ? null
            : diffDays(fromDay(drawnEndDay(period, p, today)), period.start) + 1,
        flow: flows.isEmpty ? null : Flow.values[flows.reduce(max)],
        pain: pains.isEmpty ? null : pains.reduce(max),
      ),
    );
  }

  final since = rows.firstOrNull?.start ?? addDays(today, -180);
  final covered = logs.where((l) => l.date.compareTo(since) >= 0).toList();
  final lengths = [for (final r in rows) if ((r.length ?? 0) != 0) r.length!];
  List<Dated<T>> collect<T>(T? Function(DayLog l) read) => [
    for (final l in covered)
      if (read(l) case final value?) (date: l.date, value: value),
  ];
  final noWeight = isTeen(profile, today) || profile.stage == Stage.pregnant;

  Listed? listed;
  if (options.list) {
    final from = addDays(today, -89);
    final exercise = {for (final r in data.routines) if (r.profileId == profile.id && r.kind == RoutineKind.exercise) r.id};
    final medicines = <ListedMedicine>[];
    for (final m in data.items) {
      if (m.profileId != profile.id || m.kind != ItemKind.medicine || (!options.pill && m.when == Schedule.pack)) continue;
      final times = [
        for (final l in logs)
          if (l.date.compareTo(from) >= 0)
            for (final d in l.doses)
              if (d.itemId == m.id && !(d.skipped ?? false)) d.at ?? d.time,
      ];
      if (times.isNotEmpty) medicines.add(ListedMedicine(name: m.name, times: times));
    }
    listed = Listed(
      exercise: data.ticks
          .where((t) => exercise.contains(t.itemId) && t.date.compareTo(from) >= 0 && t.date.compareTo(today) <= 0)
          .fold(0, (sum, t) => sum + (t.minutes ?? 0)),
      medicines: medicines,
    );
  }

  final content = visibleContent(profile, today);
  SummarySigns? signs;
  if (options.signs && (content.mode == BodyMode.adult || content.mode == BodyMode.teen)) {
    final mine = stableSorted(
      data.checkins.where((c) => c.profileId == profile.id && c.weekStart.compareTo(today) <= 0),
      (a, b) => a.weekStart.compareTo(b.weekStart),
    );
    final levels = <SignLevel>[];
    for (final sign in content.signs) {
      final seen = [
        for (final c in mine)
          if (c.signs[sign] case final level?) (week: c.weekStart, level: level),
      ];
      if (seen.isEmpty) continue;
      levels.add(
        SignLevel(
          sign: sign,
          latest: seen.last.level,
          highest: seen.map((s) => s.level).reduce(max),
          first: seen.where((s) => s.level > 0).firstOrNull?.week,
        ),
      );
    }
    final weeks = summary(data, profile.id, today);
    final waist = <Dated<num>>[
      for (final c in mine)
        if (c.waistCm case final cm?) (date: c.weekStart, value: cm),
    ];
    signs = SummarySigns(
      teen: content.mode == BodyMode.teen,
      facts: cycleFacts(data.periods, profile, today),
      levels: levels,
      sleep: average([for (final w in weeks) ?w.sleepH]),
      movement: average([for (final w in weeks) ?w.movement]),
      weight: content.weight && options.signWeight
          ? [
              for (final w in weeks)
                if (w.weightKg case final kg?) (date: w.start, value: kg),
            ]
          : const [],
      waist: content.waist && options.signWaist ? _lastOf(waist, 12) : const [],
      told: profile.bodySigns?.told,
    );
  }

  // How many days each was noted on, most first; ties keep the order of the list.
  List<String> noted(DayLog l) => [...l.symptoms.map(wireOf), ...?l.custom];
  final ids = <String>{...SymptomId.values.map(wireOf), for (final l in covered) ...?l.custom};
  final symptoms = [
    for (final id in ids) (symptom: id, days: covered.where((l) => noted(l).contains(id)).length),
  ].where((s) => s.days > 0);

  final cups = <ISODate, int>{};
  if (options.cup) {
    for (final t in data.ticks) {
      if (t.profileId != profile.id || t.amountMl == null || t.date.compareTo(since) < 0 || t.date.compareTo(today) > 0) continue;
      cups[t.date] = (cups[t.date] ?? 0) + t.amountMl!;
    }
  }

  final adultRecord = profile.stage != Stage.firstPeriods && !isMinor(profile, today);

  return DoctorSummary(
    lastStart: periods.lastOrNull?.start,
    rows: rows,
    range: lengths.isEmpty ? null : (min: lengths.reduce(min), max: lengths.reduce(max)),
    symptoms: stableSorted(symptoms, (a, b) => b.days - a.days),
    medicines: [
      for (final m in data.items)
        if (m.profileId == profile.id && m.kind == ItemKind.medicine && !(m.archived ?? false) && (options.pill || m.when != Schedule.pack)) m,
    ],
    mucus: options.measures && (profile.bodyNotes?.mucus ?? false) ? collect((l) => l.mucus) : const [],
    basal: options.measures && (profile.bodyNotes?.basal ?? false) && covered.any((l) => l.basal ?? false),
    cupTotals: [for (final date in cups.keys.toList()..sort()) (date: date, value: cups[date]!)],
    peri: options.peri && (profile.peri?.on ?? false) ? periChanges(data, profile, today) : null,
    temps: options.measures ? collect((l) => l.tempC) : const [],
    weights: options.measures && !noWeight ? collect((l) => l.weightKg) : const [],
    notes: options.notes ? collect((l) => l.note) : const [],
    intimacy: options.intimacy && profile.showIntimacy && adultRecord
        ? [
            for (final l in covered)
              if (l.intimacy != null || (l.sex?.broke ?? false) || l.ec != null)
                (date: l.date, value: (intimacy: l.intimacy, broke: l.sex?.broke, ec: l.ec)),
          ]
        : const [],
    // Its own tick, off each time; the method's effects go with it.
    contra: options.contra && adultRecord
        ? SummaryContra(uses: profile.contra?.uses ?? const [], effects: collect((l) => (l.effects?.isEmpty ?? true) ? null : l.effects))
        : null,
    flags: flags(profile, data.periods, data.logs, today),
    listed: listed,
    signs: signs,
    since: fromDay(toDay(since)),
  );
}
