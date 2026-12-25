/// The daily list: pure logic. Every change is returned as a list of store operations,
/// so a whole action (tick + stock) is saved, and undone, together.
/// Port of src/lib/daily.ts. `invert` is in app/actions.dart.
library;

import 'package:equatable/equatable.dart';

import '../core/dates.dart';
import '../core/sort.dart';
import 'cycle/common.dart';
import 'cycle/estimate.dart';
import 'medicines.dart';
import 'models.dart';
import 'ops.dart';

export 'routine_defaults.dart' show defaultItems;

const maxCustomItems = 15;

bool isPeriodDay(AppData data, Profile profile, ISODate date, ISODate today) {
  if (profile.stage == Stage.pregnant) return false;
  final mine = data.periods.where((p) => p.profileId == profile.id).toList();
  final p = periodLength(mine, profile);
  final day = toDay(date);
  return periodsSinceRestart(mine, profile).any((x) => day >= toDay(x.start) && day <= drawnEndDay(x, p, today));
}

List<RoutineItem> activeItems(AppData data, String profileId) =>
    stableSorted(data.routines.where((r) => r.profileId == profileId && !(r.archived ?? false)), (a, b) => a.order - b.order);

/// A row of the list. (`Row` in the web app, a name Flutter has taken.)
sealed class DailyRow extends Equatable {
  const DailyRow();
}

class ItemRow extends DailyRow {
  const ItemRow(this.item, this.ticks);
  final RoutineItem item;
  final List<RoutineTick> ticks;
  @override
  List<Object?> get props => [item, ticks];
}

class DoseRow extends DailyRow {
  const DoseRow({required this.medicine, required this.time, this.at, required this.taken, required this.skipped});
  final KitItem medicine;
  final String time;
  final String? at;
  final bool taken;
  final bool skipped;
  @override
  List<Object?> get props => [medicine, time, at, taken, skipped];
}

/// The rows of the list on [date]: routine items in her order, then medicine doses.
List<DailyRow> itemsFor(AppData data, Profile profile, ISODate date, ISODate today) {
  final period = isPeriodDay(data, profile, date, today);
  final pregnant = profile.stage == Stage.pregnant;
  final items = <DailyRow>[
    for (final item in activeItems(data, profile.id))
      if (!(pregnant && (item.kind == RoutineKind.change || item.show == RoutineShow.period)) &&
          (item.show.days?.contains(weekday(date)) ?? (item.show == RoutineShow.daily || period)))
        ItemRow(item, stableSorted(data.ticks.where((t) => t.itemId == item.id && t.date == date), (a, b) => a.time.compareTo(b.time))),
  ];
  final doses = data.logs.where((l) => l.profileId == profile.id && l.date == date).firstOrNull?.doses ?? const <Dose>[];
  final medicines = <DailyRow>[];
  for (final medicine in data.items) {
    if (medicine.profileId != profile.id || medicine.kind != ItemKind.medicine || (medicine.archived ?? false)) continue;
    // "As needed" has no times of its own; a dose she recorded still shows.
    final asNeeded = medicine.when == Schedule.asNeeded;
    if (!asNeeded && !dueOn(medicine, date, period)) continue;
    final times = asNeeded
        ? ([
            for (final d in doses)
              if (d.itemId == medicine.id) d.time,
          ]..sort())
        : medicine.times;
    for (final time in times) {
      final dose = doses.where((d) => d.itemId == medicine.id && d.time == time).firstOrNull;
      final skipped = dose?.skipped ?? false;
      medicines.add(DoseRow(medicine: medicine, time: time, at: dose?.at, taken: dose != null && !skipped, skipped: skipped));
    }
  }
  return [...items, ...medicines];
}

/// A line of the timeline. (`Entry` in the web app, a name the models have taken.)
sealed class TimelineEntry extends Equatable {
  const TimelineEntry(this.time);
  final String time;
}

class TickEntry extends TimelineEntry {
  const TickEntry({required String time, required this.tick, this.item}) : super(time);
  final RoutineTick tick;
  final RoutineItem? item;
  @override
  List<Object?> get props => [time, tick, item];
}

class DoseEntry extends TimelineEntry {
  const DoseEntry({required String time, required this.scheduled, this.medicine, this.skipped}) : super(time);
  final String scheduled;
  final KitItem? medicine;
  final bool? skipped;
  @override
  List<Object?> get props => [time, scheduled, medicine, skipped];
}

class Timeline extends Equatable {
  const Timeline({required this.entries, this.log});
  final List<TimelineEntry> entries;

  /// Shown without a time.
  final DayLog? log;

  @override
  List<Object?> get props => [entries, log];
}

Timeline timeline(AppData data, String profileId, ISODate date) {
  final log = data.logs.where((l) => l.profileId == profileId && l.date == date).firstOrNull;
  final entries = <TimelineEntry>[
    for (final tick in data.ticks)
      if (tick.profileId == profileId && tick.date == date)
        TickEntry(time: tick.time, tick: tick, item: data.routines.where((r) => r.id == tick.itemId).firstOrNull),
    for (final d in log?.doses ?? const <Dose>[])
      DoseEntry(time: d.at ?? d.time, scheduled: d.time, medicine: data.items.where((m) => m.id == d.itemId).firstOrNull, skipped: d.skipped),
  ];
  return Timeline(entries: stableSorted(entries, (a, b) => a.time.compareTo(b.time)), log: log);
}

/// The middle half of the times, widened to whole hours. Needs at least 5 ticks.
({int from, int to})? usualTime(List<String> times) {
  if (times.length < 5) return null;
  final minutes = [for (final t in times) int.parse(t.substring(0, 2)) * 60 + int.parse(t.substring(3))]..sort();
  int at(double q) => minutes[roundHalfUp(q * (minutes.length - 1))];
  final from = (at(0.25) / 60).floor();
  final to = (at(0.75) / 60).ceil();
  return (from: from, to: to == from ? from + 1 : to);
}

/// Takes one from a supply (delta −1) or gives it back (+1).
List<Op> _stockOp(AppData data, String? itemId, int delta) {
  final item = data.items.where((i) => i.id == itemId).firstOrNull;
  if (item == null || item.stock == null || item.stock! + delta < 0) return const [];
  return [Put(item.copyWith(stock: () => item.stock! + delta))];
}

List<Op> addTick(AppData data, RoutineItem item, RoutineTick tick) {
  final products = data.profiles.where((p) => p.id == tick.profileId).firstOrNull?.products;
  // Cup, cloth and period underwear never reduce stock, and neither does taking something out.
  final supply = (tick.out ?? false)
      ? null
      : switch (tick.product) {
          null => item.supplyId,
          ProductId.pad => products?.supply?[ProductId.pad] ?? item.supplyId,
          ProductId.tampon => products?.supply?[ProductId.tampon],
          _ => null,
        };
  final stock = _stockOp(data, supply, -1);
  final value = stock.isEmpty ? tick : tick.copyWith(used: () => true, supplyId: () => supply);
  return [Put(value), ...stock];
}

List<Op> removeTicks(AppData data, List<RoutineTick> ticks) {
  final ops = <Op>[for (final t in ticks) Remove(Kind.ticks, t.id)];
  final returned = <String, int>{};
  for (final t in ticks) {
    final supply = t.supplyId ?? data.routines.where((r) => r.id == t.itemId).firstOrNull?.supplyId;
    if ((t.used ?? false) && supply != null && supply.isNotEmpty) returned[supply] = (returned[supply] ?? 0) + 1;
  }
  for (final MapEntry(key: id, value: count) in returned.entries) {
    final item = data.items.where((i) => i.id == id).firstOrNull;
    if (item?.stock != null) ops.add(Put(item!.copyWith(stock: () => item.stock! + count)));
  }
  return ops;
}

DayLog emptyLog(String id, String profileId, ISODate date) => DayLog(id: id, profileId: profileId, date: date);

/// True if the log records nothing at all, so it need not be kept.
bool isEmptyLog(DayLog log) => log.toJson().entries.every(
  (e) => const ['id', 'profileId', 'date'].contains(e.key) || e.value == null || e.value == false || (e.value is List && (e.value! as List).isEmpty),
);

/// Records a scheduled dose as taken (or skipped) at [at]; clears it when [at] is null.
List<Op> setDose(AppData data, KitItem medicine, ISODate date, String time, String? at, String Function() newId, {bool skipped = false}) {
  final existing = data.logs.where((l) => l.profileId == medicine.profileId && l.date == date).firstOrNull;
  final log = existing ?? emptyLog(newId(), medicine.profileId, date);
  final index = log.doses.indexWhere((d) => d.itemId == medicine.id && d.time == time);
  final old = index < 0 ? null : log.doses[index];
  final others = [
    for (final (i, d) in log.doses.indexed)
      if (i != index) d,
  ];
  var stock = const <Op>[];
  final takes = at != null && !skipped;
  final wasSkipped = old?.skipped ?? false;
  final wasUsed = old?.used ?? false;
  if (takes && (old == null || wasSkipped)) stock = _stockOp(data, medicine.id, -1);
  if (!takes && wasUsed) stock = _stockOp(data, medicine.id, 1);
  final used = takes && (old != null && !wasSkipped ? wasUsed : stock.isNotEmpty);
  final doses = at == null ? others : [...others, Dose(itemId: medicine.id, time: time, at: at, used: used ? true : null, skipped: skipped ? true : null)];
  final next = log.copyWith(doses: doses);
  return [if (!isEmptyLog(next)) Put(next) else if (existing != null) Remove(Kind.logs, log.id), ...stock];
}
