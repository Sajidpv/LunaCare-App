/// What is still unfilled today: flow, pain, mood and each row of today's list.
/// Port of src/lib/checkin.ts.
library;

import 'daily.dart';
import 'models.dart';

/// `started`: anything at all noted for today.
({int total, int left, bool started}) checkIn(AppData data, Profile profile, ISODate today) {
  final log = data.logs.where((l) => l.profileId == profile.id && l.date == today).firstOrNull;
  final rows = (profile.daily?.hidden ?? false) ? const <DailyRow>[] : itemsFor(data, profile, today, today);
  final done = [
    log?.flow != null,
    log?.pain != null,
    log?.moods.isNotEmpty ?? false,
    for (final r in rows)
      switch (r) {
        DoseRow() => r.taken || r.skipped,
        ItemRow() => r.ticks.isNotEmpty,
      },
  ];
  return (total: done.length, left: done.where((x) => !x).length, started: log != null || data.ticks.any((x) => x.profileId == profile.id && x.date == today));
}
