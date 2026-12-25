/// Port of src/lib/cycle/periods.ts.
library;

import 'dart:math';

import '../../core/dates.dart';
import '../models.dart';
import 'common.dart';

const maxPeriodDays = 30;
const closeStartsDays = 15;

enum SaveError { future, endBeforeStart, tooLong }

sealed class SavePlan {
  const SavePlan();
}

class SaveRefused extends SavePlan {
  const SaveRefused(this.reason);
  final SaveError reason;
}

/// Starts are close but the ranges do not touch: ask "same / separate / only spotting".
class TooClose extends SavePlan {
  const TooClose(this.other);
  final Period other;
}

/// Stored directly, unless [merge]: then it must be proposed to the user first.
/// Write [period] and [closed], delete [removeIds].
class PeriodSave extends SavePlan {
  const PeriodSave({required this.merge, required this.period, required this.closed, required this.removeIds});
  final bool merge;
  final Period period;
  final List<Period> closed;
  final List<String> removeIds;
}

/// Answer to the [TooClose] question.
enum CloseAnswer { same, separate }

/// Last day known to be part of the period.
int _knownEnd(Period p) =>
    p.end != null ? toDay(p.end!) : max(toDay(p.start), p.bleedThrough != null ? toDay(p.bleedThrough!) : 0);

/// Overlapping, or at most one clear day apart.
bool _touches(Period a, Period b) => toDay(a.start) <= _knownEnd(b) + 2 && toDay(b.start) <= _knownEnd(a) + 2;

Period _union(Period a, Period b) {
  final (first, second) = a.start.compareTo(b.start) <= 0 ? (a, b) : (b, a);
  final members = [first, second];
  final ends = [for (final m in members) if (m.end != null) toDay(m.end!)];
  final maxEnd = ends.isEmpty ? null : ends.reduce(max);
  final bleeds = [for (final m in members) ?m.bleedThrough]..sort();
  final open = maxEnd == null || members.any((m) => m.end == null && _knownEnd(m) > maxEnd);

  return Period(
    id: first.id,
    profileId: first.profileId,
    start: first.start,
    end: open ? null : fromDay(maxEnd),
    bleedThrough: open ? bleeds.lastOrNull : null,
    excludeCycle: (first.excludeCycle ?? false) ? true : null,
  );
}

/// End given to an open period when a later one starts.
Period _closeBefore(Period open, ISODate nextStart, int periodLength) {
  final wanted = max(open.bleedThrough != null ? toDay(open.bleedThrough!) : 0, toDay(open.start) + periodLength - 1);
  final end = max(toDay(open.start), min(wanted, toDay(nextStart) - 3));
  return open.copyWith(end: () => fromDay(end), bleedThrough: () => null);
}

/// [periodLength] is the expected period length, used when closing an open period.
SavePlan planSave(
  List<Period> existing,
  Period candidate, {
  required ISODate today,
  required int periodLength,
  CloseAnswer? tooClose,
}) {
  final end = candidate.end;
  if (candidate.start.compareTo(today) > 0 || (end != null && end.compareTo(today) > 0)) {
    return const SaveRefused(SaveError.future);
  }
  if (end != null && end.compareTo(candidate.start) < 0) return const SaveRefused(SaveError.endBeforeStart);
  if (end != null && toDay(end) - toDay(candidate.start) + 1 > maxPeriodDays) return const SaveRefused(SaveError.tooLong);

  final previousVersion = existing.where((p) => p.id == candidate.id).firstOrNull;
  var others = byStart(existing.where((p) => p.profileId == candidate.profileId && p.id != candidate.id));
  var period = candidate;
  final absorbed = <String>[];
  var merged = false;

  void absorb(Period other) {
    period = _union(period, other);
    absorbed.add(other.id);
    others = others.where((o) => o.id != other.id).toList();
    merged = true;
  }

  void absorbTouching() {
    for (;;) {
      final hit = others.where((o) => _touches(o, period)).firstOrNull;
      if (hit == null) return;
      absorb(hit);
    }
  }

  absorbTouching();

  // Editing only the end of an already separate period must not ask again.
  if (previousVersion == null || previousVersion.start != candidate.start) {
    final near = others.where((o) => (toDay(o.start) - toDay(period.start)).abs() < closeStartsDays).firstOrNull;
    if (near != null && tooClose == null) return TooClose(near);
    if (near != null && tooClose == CloseAnswer.same) {
      absorb(near);
      absorbTouching();
    }
  }

  if (merged) {
    final last = period.end != null ? toDay(period.end!) : _knownEnd(period);
    if (last - toDay(period.start) + 1 > maxPeriodDays) return const SaveRefused(SaveError.tooLong);
  }

  final next = others.where((o) => o.start.compareTo(period.start) > 0).firstOrNull;
  if (period.end == null && next != null) period = _closeBefore(period, next.start, periodLength);

  final closed = [
    for (final o in others)
      if (o.end == null && o.start.compareTo(period.start) < 0) _closeBefore(o, period.start, periodLength),
  ];

  final removeIds = [
    for (final id in [candidate.id, ...absorbed])
      if (id != period.id && (id != candidate.id || previousVersion != null)) id,
  ];
  return PeriodSave(merge: merged, period: period, closed: closed, removeIds: removeIds);
}
