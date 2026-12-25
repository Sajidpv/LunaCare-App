/// When her medicines are due. The app records what she types; it never suggests one.
/// Port of src/lib/medicines.ts. SCHEDULES and PURPOSES are [Schedule.values] and [Purpose.values].
library;

import '../core/dates.dart';
import '../core/sort.dart';
import 'models.dart';

/// [period] says whether [date] is a period day. "As needed" is never due.
bool dueOn(KitItem item, ISODate date, bool period) {
  final start = item.start, end = item.end;
  if ((start != null && date.compareTo(start) < 0) || (end != null && date.compareTo(end) > 0)) return false;
  return switch (item.when) {
    Schedule.asNeeded => false,
    Schedule.pack => start != null && (item.pack?.type != PackType.p21 || packDay(item, date) <= 21),
    Schedule.period => period,
    Schedule.weekdays => item.days?.contains(weekday(date)) ?? false,
    Schedule.interval => start == null || (item.every ?? 0) == 0 || diffDays(date, start) % item.every! == 0,
    Schedule.daily || null => true,
  };
}

/// 1–28: where [date] falls in the pack that began on the item's start.
int packDay(KitItem item, ISODate date) => diffDays(date, item.start!) % 28 + 1;

/// The day before [today] if a pill was due then and nothing was recorded.
ISODate? unmarkedPill(AppData data, KitItem item, ISODate today) {
  final date = addDays(today, -1);
  if (item.when != Schedule.pack || (item.archived ?? false) || !dueOn(item, date, false)) return null;
  final doses = data.logs.where((l) => l.profileId == item.profileId && l.date == date).firstOrNull?.doses ?? const [];
  return doses.any((d) => d.itemId == item.id) ? null : date;
}

/// The first day from [today] on which it is due by the calendar, or null if it has ended.
ISODate? nextDue(KitItem item, ISODate today) {
  final start = item.start;
  final from = start != null && start.compareTo(today) > 0 ? start : today;
  for (var i = 0; i <= 366; i++) {
    final date = addDays(from, i);
    if (dueOn(item, date, true)) return date;
  }
  return null;
}

/// Every dose recorded for one medicine, newest first.
List<({ISODate date, Dose dose})> doseHistory(AppData data, KitItem item) => stableSorted(
  [
    for (final l in data.logs)
      if (l.profileId == item.profileId)
        for (final d in l.doses)
          if (d.itemId == item.id) (date: l.date, dose: d),
  ],
  (a, b) {
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : (b.dose.at ?? b.dose.time).compareTo(a.dose.at ?? a.dose.time);
  },
);
