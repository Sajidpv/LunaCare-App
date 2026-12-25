/// Twelve months without bleeding. Empty logs are not proof, so she is asked (SPEC-EXTRA §2).
/// Port of src/lib/cycle/gap.ts.
library;

import '../../core/dates.dart';
import '../models.dart';
import 'common.dart';

/// The same day of the month a year on; 29 February becomes 28 February.
ISODate yearAfter(ISODate date) {
  final next = '${int.parse(date.substring(0, 4)) + 1}${date.substring(4)}';
  return next.endsWith('-02-29') ? '${next.substring(0, 8)}28' : next;
}

/// Every day she logged bleeding, a period's first and confirmed last day included, oldest first.
List<ISODate> bleedingDays(Profile profile, List<Period> periods, List<DayLog> logs) => [
  for (final p in periods)
    if (p.profileId == profile.id) ...[p.start, p.end ?? p.bleedThrough ?? p.start],
  for (final l in logs)
    if (l.profileId == profile.id && l.flow != null && l.flow != Flow.none) l.date,
]..sort();

/// The latest bleeding that came 12 months or more after the one before it.
({ISODate from, ISODate to})? longGap(Profile profile, List<Period> periods, List<DayLog> logs, ISODate today) {
  final days = bleedingDays(profile, periods, logs).where((d) => d.compareTo(today) <= 0).toList();
  for (var i = days.length - 1; i > 0; i--) {
    final before = days[i - 1], to = days[i];
    if (to.compareTo(yearAfter(before)) >= 0 && !touchesPregnancy(before, to, profile.pastPregnancies)) {
      return (from: addDays(before, 1), to: to);
    }
  }
  return null;
}

/// True when nothing has been logged for 12 months since the last bleeding.
bool yearWithout(Profile profile, List<Period> periods, List<DayLog> logs, ISODate today) {
  final last = bleedingDays(profile, periods, logs).where((d) => d.compareTo(today) <= 0).lastOrNull;
  return last != null && today.compareTo(yearAfter(last)) >= 0;
}
