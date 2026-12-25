/// Sources. Adult ranges are from FIGO 2018 (Munro, Critchley, Fraser, Int J Gynaecol
/// Obstet 143:393–408, doi:10.1002/ijgo.12666): frequency 24–38 days, duration ≤ 8 days,
/// shortest-to-longest variation ≤ 7–9 days. Adolescent ranges are from ACOG Committee
/// Opinion 651 (2015): 21–45 days, ≤ 7 days, evaluate at 90 days without a period, a pad
/// or tampon every 1–2 hours, no menarche by 15. The "≥ 2 of 6" counts, flags 6–7 and the
/// pain rule are product choices to avoid alarm, not clinical criteria.
///
/// A gynaecologist should review these rules before public release.
///
/// Port of src/lib/cycle/flags.ts.
library;

import 'dart:math';

import 'package:equatable/equatable.dart';

import '../../core/dates.dart';
import '../../core/sort.dart';
import '../models.dart';
import 'common.dart';
import 'estimate.dart';
import 'gap.dart';
import 'method.dart';

/// The words of [methodFlagIds] come with the contraception strings.
enum FlagId {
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
}

const methodFlagIds = {FlagId.strings, FlagId.coilSigns, FlagId.ectopic, FlagId.bleedAfterSex, FlagId.chhayaLate, FlagId.device};

/// mention: "Worth mentioning to a doctor". soon: "See a doctor soon". now: contact now.
enum FlagLevel { mention, soon, now }

class Flag extends Equatable {
  const Flag(this.id, this.level, this.signature);

  final FlagId id;
  final FlagLevel level;

  /// Changes only when the underlying data changes, so a dismissed flag can return.
  final String signature;

  @override
  List<Object?> get props => [id, level, signature];
}

List<T> _lastOf<T>(List<T> list, int n) => list.length > n ? list.sublist(list.length - n) : list;

List<Flag> flags(Profile profile, List<Period> allPeriods, List<DayLog> allLogs, ISODate today) {
  final periods = byStart(allPeriods.where((p) => p.profileId == profile.id));
  final logs = stableSorted(
    allLogs.where((l) => l.profileId == profile.id && l.date.compareTo(today) <= 0),
    (a, b) => a.date.compareTo(b.date),
  );
  final out = <Flag>[];
  void add(FlagId id, FlagLevel level, String signature) => out.add(Flag(id, level, signature));

  final intervals = <({ISODate start, int length})>[];
  for (var i = 0; i + 1 < periods.length; i++) {
    final a = periods[i], b = periods[i + 1];
    if ((a.excludeCycle ?? false) || touchesPregnancy(a.start, b.start, profile.pastPregnancies)) continue;
    if (touchesMethod(profile, a.start, b.start)) continue;
    intervals.add((start: a.start, length: diffDays(b.start, a.start)));
  }
  final recent = _lastOf(intervals, 6);
  final pregnant = profile.stage == Stage.pregnant;

  // In perimenopause change is expected, so the two cycle-length rules are off.
  final peri = (profile.peri?.on ?? false) && profile.stage == Stage.cycling;
  final gap = peri ? longGap(profile, allPeriods, logs, today) : null;
  if (gap != null && profile.peri!.confirmedGap == gap.to) {
    add(FlagId.afterTwelve, profile.hormonal ? FlagLevel.mention : FlagLevel.soon, gap.to);
  }

  final method = pregnant ? null : methodState(profile, periods, today);
  final id = method?.use.method;
  // Chhaya and breastfeeding move dates on their own, so the length rules say nothing.
  final own = id != MethodId.chhaya && id != MethodId.lam;
  if (!profile.hormonal && !pregnant) {
    final (lo, hi) = profile.stage == Stage.firstPeriods ? (21, 45) : (24, 38);
    final outside = [for (final i in recent) if (i.length < lo || i.length > hi) i];
    if (own && !peri && outside.length >= 2) add(FlagId.cycleLength, FlagLevel.mention, outside.map((i) => i.start).join(','));

    if (own && !peri && profile.stage == Stage.cycling && recent.length >= 4) {
      final lengths = [for (final i in recent) i.length];
      final lowest = lengths.reduce(min), highest = lengths.reduce(max);
      if (highest - lowest > 9) add(FlagId.variation, FlagLevel.mention, '$lowest-$highest');
    }

    final last = periodsSinceRestart(periods, profile).lastOrNull;
    final dated = method == null || method.period == PeriodKind.cycle;
    if (own && dated && last != null && diffDays(today, last.start) > 90) {
      add(FlagId.noPeriod, peri ? FlagLevel.mention : FlagLevel.soon, last.start);
    }
  }

  final limit = profile.stage == Stage.firstPeriods ? 7 : 8;
  final long = _lastOf(periods, 6).where((p) {
    final confirmed = p.end ?? p.bleedThrough;
    return confirmed != null && diffDays(confirmed, p.start) + 1 > limit;
  }).toList();
  if (long.isNotEmpty) {
    add(FlagId.longBleeding, long.length >= 2 ? FlagLevel.soon : FlagLevel.mention, long.map((p) => p.start).join(','));
  }

  final soakingSince = periods.length >= 2 ? periods[periods.length - 2].start : addDays(today, -90);
  final soaking = [for (final l in logs) if ((l.soaking ?? false) && l.date.compareTo(soakingSince) >= 0) l];
  if (soaking.isNotEmpty) add(FlagId.soaking, FlagLevel.soon, soaking.last.date);

  final latest = _lastOf(periods, 3);
  final painful = <ISODate>[];
  for (var i = 0; i < latest.length; i++) {
    final from = latest[i].start;
    final before = i + 1 < latest.length ? latest[i + 1].start : null;
    if (logs.any((l) => l.pain == 3 && l.date.compareTo(from) >= 0 && (before == null || l.date.compareTo(before) < 0))) painful.add(from);
  }
  if (painful.length >= 2) add(FlagId.severePain, FlagLevel.mention, painful.join(','));

  final p = periodLength(periods, profile);
  final spotting = [
    for (final l in logs)
      if (l.flow == Flow.spotting &&
          diffDays(today, l.date) < 60 &&
          !settling(profile, l.date) &&
          !periods.any((x) => l.date.compareTo(x.start) >= 0 && toDay(l.date) <= drawnEndDay(x, p, today)))
        l,
  ];
  if (!pregnant && spotting.length >= 3) add(FlagId.spotting, FlagLevel.mention, spotting.last.date);

  if (pregnant) {
    final since = profile.pregnancy?.startedOn ?? addDays(profile.createdAt.substring(0, 10), -1);
    final dates = [
      for (final l in logs)
        if (l.date.compareTo(since) >= 0 && l.flow != null && l.flow != Flow.none) l.date,
      for (final x in periods)
        if (x.start.compareTo(since) >= 0) x.start,
    ]..sort();
    if (dates.isNotEmpty) add(FlagId.pregnancyBleeding, FlagLevel.now, dates.last);
  }

  methodFlags(profile, [for (final x in allPeriods) if (x.profileId == profile.id) x], logs, today, add);

  return out;
}

List<Flag> visibleFlags(List<Flag> list, Map<String, String> dismissed) =>
    [for (final f in list) if (dismissed['flag:${f.id.name}'] != f.signature) f];
