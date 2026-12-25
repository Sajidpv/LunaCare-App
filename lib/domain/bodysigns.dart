/// Body signs: pure logic. It records and counts; it never combines signs into a verdict,
/// a score or a risk. Thresholds for irregular cycles: 2023 international PCOS guideline
/// (Teede et al., doi:10.1210/clinem/dgad463), rule 1.1.1. SPEC §4.7 flags are separate.
/// Port of src/lib/bodysigns.ts.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';

import '../core/dates.dart';
import '../core/sort.dart';
import 'age.dart';
import 'cycle/common.dart';
import 'insights.dart';
import 'models.dart';

const summaryWeeks = 12;

/// A birth date under 18 decides. Unknown age counts as under 18 once the module has been opened.
bool isTeen(Profile profile, ISODate today) =>
    profile.stage == Stage.firstPeriods || isMinor(profile, today) || (profile.bodySigns != null && profile.bodySigns!.adult != true);

/// The Monday that starts the week of [date].
ISODate weekStartOf(ISODate date) => addDays(date, -((weekday(date) + 6) % 7));

enum BodyMode { off, adult, teen, pregnant }

class BodyContent extends Equatable {
  const BodyContent(this.mode, {this.signs = const [], this.meals = false, this.weight = false, this.waist = false, this.plans = false});

  final BodyMode mode;
  final List<SignId> signs;
  final bool meals;
  final bool weight;
  final bool waist;

  /// Food and Movement pages (adult content only).
  final bool plans;

  @override
  List<Object?> get props => [mode, signs, meals, weight, waist, plans];
}

BodyContent visibleContent(Profile profile, ISODate today) {
  final b = profile.bodySigns;
  if (b == null || !b.enabled) return const BodyContent(BodyMode.off);
  if (profile.stage == Stage.pregnant) return const BodyContent(BodyMode.pregnant);
  if (isTeen(profile, today)) return const BodyContent(BodyMode.teen, signs: [SignId.acne, SignId.hairGrowth]);
  return BodyContent(
    BodyMode.adult,
    signs: [for (final s in SignId.values) if (b.track.contains(s)) s],
    meals: true,
    weight: b.showWeight,
    waist: b.showWaist,
    plans: true,
  );
}

class CycleFacts extends Equatable {
  const CycleFacts({
    required this.hormonal,
    required this.cycles,
    this.longest,
    required this.under21,
    required this.over35,
    this.sinceLast,
    required this.fullYear,
  });

  /// Counts are hidden while on hormonal contraception.
  final bool hormonal;

  /// Cycles that ended in the last 12 months.
  final int cycles;
  final int? longest;
  final int under21;
  final int over35;
  final int? sinceLast;

  /// Logs go back 12 months or more, so "fewer than 8 in a year" can be shown.
  final bool fullYear;

  @override
  List<Object?> get props => [hormonal, cycles, longest, under21, over35, sinceLast, fullYear];
}

CycleFacts cycleFacts(List<Period> allPeriods, Profile profile, ISODate today) {
  final periods = periodsSinceRestart(allPeriods.where((p) => p.profileId == profile.id), profile)
      .where((p) => p.start.compareTo(today) <= 0)
      .toList();
  final yearAgo = addDays(today, -365);
  final lengths = <int>[];
  for (var i = 0; i + 1 < periods.length; i++) {
    final a = periods[i], b = periods[i + 1];
    if (b.start.compareTo(yearAgo) <= 0 || (a.excludeCycle ?? false)) continue;
    if (touchesPregnancy(a.start, b.start, profile.pastPregnancies)) continue;
    lengths.add(diffDays(b.start, a.start));
  }
  final last = periods.lastOrNull;
  return CycleFacts(
    hormonal: profile.hormonal,
    cycles: lengths.length,
    longest: lengths.isEmpty ? null : lengths.reduce(max),
    under21: lengths.where((l) => l < 21).length,
    over35: lengths.where((l) => l > 35).length,
    sinceLast: last == null ? null : diffDays(today, last.start),
    fullYear: periods.isNotEmpty && periods.first.start.compareTo(yearAgo) <= 0,
  );
}

/// Minutes of exercise ticks in the week that starts on [weekStart].
int tickMinutes(AppData data, String profileId, ISODate weekStart) {
  final end = addDays(weekStart, 6);
  final exercise = {for (final r in data.routines) if (r.profileId == profileId && r.kind == RoutineKind.exercise) r.id};
  return data.ticks
      .where((t) => exercise.contains(t.itemId) && t.date.compareTo(weekStart) >= 0 && t.date.compareTo(end) <= 0)
      .fold(0, (sum, t) => sum + (t.minutes ?? 0));
}

class BodyWeek extends Equatable {
  const BodyWeek({
    required this.start,
    this.checkIn,
    required this.listMinutes,
    this.movement,
    this.sleepH,
    required this.moodDays,
    this.weightKg,
  });

  final ISODate start;
  final CheckIn? checkIn;
  final int listMinutes;

  /// Check-in minutes + daily-list minutes, each counted once. Null if neither.
  final int? movement;

  /// Average of the days logged.
  final num? sleepH;

  /// Days with low, irritable or anxious logged.
  final int moodDays;

  /// Latest in the week.
  final num? weightKg;

  @override
  List<Object?> get props => [start, checkIn, listMinutes, movement, sleepH, moodDays, weightKg];
}

const _hardMoods = [MoodId.low, MoodId.irritable, MoodId.anxious];

/// The last 12 weeks, oldest first. Blank weeks stay blank.
List<BodyWeek> summary(AppData data, String profileId, ISODate today) {
  final current = weekStartOf(today);
  return List.generate(summaryWeeks, (i) {
    final start = addDays(current, -7 * (summaryWeeks - 1 - i));
    final end = addDays(start, 6);
    final checkIn = data.checkins.where((c) => c.profileId == profileId && c.weekStart == start).firstOrNull;
    final logs = stableSorted(
      data.logs.where((l) => l.profileId == profileId && l.date.compareTo(start) >= 0 && l.date.compareTo(end) <= 0),
      (a, b) => a.date.compareTo(b.date),
    );
    final listMinutes = tickMinutes(data, profileId, start);
    return BodyWeek(
      start: start,
      checkIn: checkIn,
      listMinutes: listMinutes,
      movement: checkIn?.otherMin == null && listMinutes == 0 ? null : (checkIn?.otherMin ?? 0) + listMinutes,
      sleepH: average([for (final l in logs) ?l.sleepH]),
      moodDays: logs.where((l) => l.moods.any(_hardMoods.contains)).length,
      weightKg: [for (final l in logs) ?l.weightKg].lastOrNull,
    );
  });
}
