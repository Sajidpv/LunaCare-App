/// What the contraception method does to estimates (SPEC-CONTRA §2, §3, §6). Pure.
/// Port of src/lib/cycle/method.ts. The web app downloads it only for people with a method
/// record (hook.ts); here it is always present.
library;

import 'package:equatable/equatable.dart';

import '../../core/dates.dart';
import '../health.dart' show ReasonId;
import '../models.dart';
import 'flags.dart';
import 'status.dart';

enum MethodPhase { starting, on, late, lapsed, unconfirmed }

/// `withBreak` is the web app's `break`.
enum PeriodKind { cycle, withBreak, none }

enum ChanceKind { levels, cycleOnly, line, hidden }

const hormonalMethods = [
  MethodId.pillCombined,
  MethodId.pillPop,
  MethodId.pillUnsure,
  MethodId.injection,
  MethodId.implant,
  MethodId.ius,
  MethodId.patch,
  MethodId.ring,
];
const pillMethods = [MethodId.pillCombined, MethodId.pillPop, MethodId.pillUnsure];
const iudMethods = [MethodId.ius, MethodId.copper];

/// Cycles that touch these say nothing about her own cycle.
const _changesCycle = [...hormonalMethods, MethodId.lam, MethodId.chhaya];

/// Implants and the like: what a doctor must be told of in a pregnancy.
const _devices = [...iudMethods, MethodId.implant, MethodId.sterilF, MethodId.sterilM];

/// Methods from before the last pregnancy are over, whether or not she said so.
ISODate _restart(Profile profile) => profile.pastPregnancies.fold('', (m, p) => p.to.compareTo(m) > 0 ? p.to : m);

MethodUse? currentUse(Profile profile) {
  final from = _restart(profile);
  return profile.contra?.uses.where((u) => u.end == null && u.start.compareTo(from) >= 0).firstOrNull;
}

Iterable<MethodUse> _changing(Profile profile) => profile.contra?.uses.where((u) => _changesCycle.contains(u.method)) ?? const [];

/// True if the cycle from [from] to [to] overlaps such a method, or its first week off it.
bool touchesMethod(Profile profile, ISODate from, ISODate to) => _changing(profile).any(
  (u) => to.compareTo(u.start) > 0 && (u.end == null || from.compareTo(addDays(u.end!, 7)) <= 0),
);

/// A bleed while on a hormonal method, or breastfeeding, is not a period of her own cycle.
bool isMethodBleed(Profile profile, ISODate date) =>
    profile.contra?.uses.any(
      (u) => hormonalMethods.contains(u.method) && date.compareTo(u.start) >= 0 && (u.end == null || date.compareTo(addDays(u.end!, 7)) <= 0),
    ) ??
    false;

/// Stopped such a method and no period of her own since: no dates and no levels yet.
bool afterStop(Profile profile, List<Period> periods) {
  final now = currentUse(profile)?.method;
  if (now != null && hormonalMethods.contains(now)) return false;
  final from = _restart(profile);
  final ends = [for (final u in _changing(profile)) if (u.end != null && u.end!.compareTo(from) >= 0) u.end!]..sort();
  final stopped = ends.lastOrNull;
  return stopped != null && !periods.any((p) => p.start.compareTo(addDays(stopped, 7)) > 0);
}

/// The pack she linked, or else her only contraception pack.
KitItem? packOf(MethodUse use, List<KitItem> items) {
  final packs = items.where((i) => i.when == Schedule.pack && !(i.archived ?? false)).toList();
  return packs.where((i) => use.itemIds?.contains(i.id) ?? false).firstOrNull ?? (packs.length == 1 ? packs[0] : null);
}

/// Days of each 28 with a bleed expected, and the day the count starts.
({ISODate start, int days})? _breakDays(MethodUse use, List<KitItem> items) {
  if (use.method == MethodId.patch || use.method == MethodId.ring) return (start: use.start, days: 7);
  final item = packOf(use, items);
  final days = switch (item?.pack?.type) {
    PackType.p21 => 7,
    PackType.p28 => item!.pack!.inactive ?? 0,
    _ => 0,
  };
  final start = item?.start;
  return days != 0 && start != null ? (start: start, days: days) : null;
}

PeriodKind periodKind(MethodUse? use, List<Period> periods, [List<KitItem> items = const []]) => switch (use?.method) {
  MethodId.patch || MethodId.ring => PeriodKind.withBreak,
  MethodId.pillCombined => _breakDays(use!, items) != null ? PeriodKind.withBreak : PeriodKind.none,
  MethodId.lam => periods.any((p) => p.start.compareTo(use!.start) >= 0) ? PeriodKind.cycle : PeriodKind.none,
  final method => method != null && hormonalMethods.contains(method) ? PeriodKind.none : PeriodKind.cycle,
};

ISODate shotDue(MethodUse use) => use.due ?? addMonths(use.shots?.lastOrNull ?? use.start, 3);

/// Days after the due date on which the injection may still be given.
int shotGrace(MethodUse use) => use.kind == MethodKind.antara ? 28 : 0;

MethodPhase _phase(MethodUse use, List<Period> periods, ISODate today) {
  switch (use.method) {
    case MethodId.injection:
      final late = diffDays(today, shotDue(use));
      if (late > shotGrace(use)) return MethodPhase.lapsed;
      if (late > 0) return MethodPhase.late;
    case MethodId.implant || MethodId.ius || MethodId.copper:
      if (use.replaceBy != null && today.compareTo(use.replaceBy!) > 0) return MethodPhase.lapsed;
    case MethodId.lam:
      if (use.checked != null ||
          periodKind(use, periods) == PeriodKind.cycle ||
          (use.birth != null && today.compareTo(addMonths(use.birth!, 6)) >= 0)) {
        return MethodPhase.lapsed;
      }
      if (use.birth == null) return MethodPhase.unconfirmed;
    case MethodId.sterilF || MethodId.sterilM:
      return use.confirmed != null ? MethodPhase.on : MethodPhase.unconfirmed;
    case MethodId.none || MethodId.other:
      return MethodPhase.on;
    default:
  }
  return diffDays(today, use.start) < 7 ? MethodPhase.starting : MethodPhase.on;
}

ChanceKind _chanceKind(MethodUse use, MethodPhase state, PeriodKind period) => switch (use.method) {
  MethodId.none || MethodId.withdrawal || MethodId.condom || MethodId.fertilityAware => ChanceKind.levels,
  MethodId.chhaya || MethodId.other => ChanceKind.hidden,
  MethodId.lam => period == PeriodKind.cycle ? ChanceKind.levels : ChanceKind.hidden,
  MethodId.sterilF || MethodId.sterilM => state == MethodPhase.unconfirmed ? ChanceKind.levels : ChanceKind.cycleOnly,
  MethodId.copper => state == MethodPhase.lapsed ? ChanceKind.hidden : ChanceKind.cycleOnly,
  _ => state == MethodPhase.lapsed ? ChanceKind.hidden : ChanceKind.line,
};

class MethodNow extends Equatable {
  const MethodNow({required this.use, required this.state, required this.period, required this.chance, this.breakWindow});

  final MethodUse use;
  final MethodPhase state;
  final PeriodKind period;
  final ChanceKind chance;

  /// The break going on, or the next one.
  final ({ISODate from, ISODate to})? breakWindow;

  @override
  List<Object?> get props => [use, state, period, chance, breakWindow];
}

MethodNow? methodState(Profile profile, List<Period> periods, ISODate today, [List<KitItem> items = const []]) {
  final use = currentUse(profile);
  if (use == null) return null;
  final period = periodKind(use, periods, items);
  final state = _phase(use, periods, today);
  final found = period == PeriodKind.withBreak ? _breakDays(use, items) : null;
  ({ISODate from, ISODate to})? window;
  if (found != null) {
    final day = diffDays(today, found.start) % 28; // 0-based
    final from = addDays(today, 28 - found.days - day);
    window = (from: from, to: addDays(from, found.days - 1));
  }
  return MethodNow(use: use, state: state, period: period, chance: _chanceKind(use, state, period), breakWindow: window);
}

/// Spotting is usual while a new method settles (product choice).
bool settling(Profile profile, ISODate date) =>
    profile.contra?.uses.any(
      (u) =>
          date.compareTo(u.start) >= 0 &&
          (iudMethods.contains(u.method) || hormonalMethods.contains(u.method)) &&
          date.compareTo(addMonths(u.start, iudMethods.contains(u.method) ? 6 : 3)) < 0,
    ) ??
    false;

/// The flags that only a method brings. [logs] are hers, oldest first, up to today.
void methodFlags(
  Profile profile,
  List<Period> periods,
  List<DayLog> logs,
  ISODate today,
  void Function(FlagId id, FlagLevel level, String signature) add,
) {
  final pregnant = profile.stage == Stage.pregnant;
  final method = pregnant ? null : methodState(profile, periods, today);
  final starts = [for (final p in periods) p.start]..sort();
  final last = starts.lastOrNull;
  if (method?.use.method == MethodId.chhaya && last != null && diffDays(today, last) > (profile.typicalCycle ?? 28) + 15) {
    add(FlagId.chhayaLate, FlagLevel.soon, last);
  }

  final use = currentUse(profile);
  Iterable<DayLog> within(int days) => logs.where((l) => diffDays(today, l.date) < days);
  ISODate? latest(Iterable<DayLog> list) => list.lastOrNull?.date;
  bool has(DayLog l, List<EffectId> any) => l.effects?.any(any.contains) ?? false;
  final sex = latest(within(90).where((l) => has(l, const [EffectId.bleedAfterSex])));
  if (sex != null) add(FlagId.bleedAfterSex, FlagLevel.mention, sex);

  // Pregnancy ends the pause on reminders, not the need to tell the doctor.
  final before = profile.contra?.uses.lastOrNull;
  if (pregnant && before != null && _devices.contains(before.method)) add(FlagId.device, FlagLevel.now, before.id);

  if (!pregnant && use != null && iudMethods.contains(use.method)) {
    final string = latest(within(60).where((l) => l.date.compareTo(use.start) >= 0 && has(l, const [EffectId.strings, EffectId.cameOut])));
    if (string != null) add(FlagId.strings, FlagLevel.soon, string);
    final signs = latest(within(7).where((l) => l.pain == 3 || has(l, const [EffectId.fever, EffectId.smellyDischarge])));
    if (signs != null) add(FlagId.coilSigns, FlagLevel.now, signs);
  }
  if (!pregnant && use != null && _devices.contains(use.method)) {
    final sign = latest(within(7).where((l) => (l.pain ?? 0) >= 2 || l.symptoms.contains(SymptomId.pelvicPain) || l.flow == Flow.spotting));
    final asked = profile.dismissed['couldPregnant'];
    final late = method?.period == PeriodKind.none
        // With no dates to be late for, only her own "yes" counts.
        ? asked != null && asked.isNotEmpty && diffDays(today, asked) < 14
        : const ['late', 'lapsed'].contains(status(periods, profile, today).kind);
    if (sign != null && late) add(FlagId.ectopic, FlagLevel.now, sign);
  }
}

/// The rules the health card lists as checked.
List<ReasonId> methodRules(Profile profile, List<ReasonId> list) {
  final use = currentUse(profile);
  if (use == null) return list;
  var out = list;
  if (use.method == MethodId.chhaya || use.method == MethodId.lam) {
    out = out.where((r) => !const [ReasonId.cycleLength, ReasonId.variation, ReasonId.noPeriod].contains(r)).toList();
  }
  if (use.method == MethodId.chhaya) out = [...out, ReasonId.chhayaLate];
  if (periodKind(use, const []) != PeriodKind.cycle) out = out.where((r) => r != ReasonId.noPeriod).toList();
  if (iudMethods.contains(use.method)) out = [...out, ReasonId.strings, ReasonId.coilSigns];
  if (_devices.contains(use.method)) out = [...out, ReasonId.ectopic, ReasonId.bleedAfterSex];
  return out;
}
