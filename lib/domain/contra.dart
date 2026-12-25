/// Method records, dates, and what follows unprotected sex (SPEC-CONTRA §3, §5, §6). Pure.
/// Port of src/lib/contra.ts.
library;

import 'package:equatable/equatable.dart';

import '../core/dates.dart';
import '../core/sort.dart';
import 'age.dart';
import 'cycle/estimate.dart';
import 'cycle/method.dart';
import 'gates.dart';
import 'medicines.dart';
import 'models.dart';

/// Who may see method pages and sex notes. An unknown age is asked, never assumed.
Gate adultGate(Profile profile, ISODate today) {
  if (profile.stage == Stage.firstPeriods || isMinor(profile, today)) return Gate.hidden;
  if (profile.birthYear != null || (profile.contra?.adult ?? false) || (profile.products?.adult ?? false)) return Gate.ok;
  return profile.contra?.adult == false || profile.products?.adult == false ? Gate.hidden : Gate.ask;
}

/// [profile] with these parts of its contraception record changed; the record is made if absent.
Profile withContra(Profile profile, {List<MethodUse>? uses, bool? show, bool? adult, bool? trying, bool? onCalendar}) {
  final old = profile.contra ?? const Contra(uses: [], show: false);
  return profile.copyWith(
    contra: () => Contra(
      uses: uses ?? old.uses,
      show: show ?? old.show,
      adult: adult ?? old.adult,
      trying: trying ?? old.trying,
      onCalendar: onCalendar ?? old.onCalendar,
    ),
  );
}

List<MethodUse> _ended(List<MethodUse> uses, ISODate on) => [
  for (final u in uses) u.end != null ? u : u.copyWith(end: () => on.compareTo(u.start) > 0 ? on : u.start),
];

/// One main method at a time: a new one ends the old one.
Profile setMethod(Profile profile, MethodUse use) {
  final all = [..._ended(profile.contra?.uses ?? const [], use.start), use];
  final uses = all.length > 30 ? all.sublist(all.length - 30) : all;
  return withContra(profile, uses: uses, show: true).copyWith(hormonal: hormonalMethods.contains(use.method));
}

Profile stopMethod(Profile profile, ISODate today) => withContra(profile, uses: _ended(profile.contra?.uses ?? const [], today)).copyWith(hormonal: false);

Profile updateUse(Profile profile, MethodUse use) =>
    withContra(profile, uses: [for (final u in profile.contra?.uses ?? const <MethodUse>[]) u.id == use.id ? use : u]);

/// A word key, and the number that goes into it.
typedef MethodLine = ({String key, int? n});

/// The line about how well it works, or what to do instead of a reassuring one.
MethodLine? methodLine(MethodUse use, MethodPhase state) {
  final method = use.method;
  MethodLine line(String key, [int? n]) => (key: 'contra.$key', n: n);
  bool isAny(List<MethodId> ids) => ids.contains(method);
  const inside = [MethodId.implant, MethodId.ius, MethodId.copper];
  if (method == MethodId.injection) {
    if (state == MethodPhase.late) return line('shotLate');
    if (state == MethodPhase.lapsed) return line(use.kind == MethodKind.antara ? 'shotOver' : 'shotOther');
  }
  if (state == MethodPhase.lapsed) {
    return line(
      method == MethodId.lam
          ? 'lamEnded'
          : isAny(inside)
          ? 'pastReplace'
          : 'lapsed',
    );
  }
  if (method == MethodId.none) return null;
  if (state == MethodPhase.starting) return line('starting');
  if (isAny(const [...pillMethods, MethodId.patch, MethodId.ring])) return line('line', 9);
  if (method == MethodId.injection) return line('line', 6);
  if (method == MethodId.fertilityAware) return line('line', 24);
  if (isAny(inside)) return line('lineLow');
  if (isAny(const [MethodId.sterilF, MethodId.sterilM])) return line('sterLine');
  return line(switch (method) {
    MethodId.condom => 'condomLine',
    MethodId.withdrawal => 'less',
    MethodId.lam => 'lamLine',
    MethodId.chhaya => 'chhayaDelay',
    _ => 'askProvider',
  });
}

/// What the log sheet offers first; nothing here says the method caused it.
({List<SymptomId> symptoms, List<EffectId> effects}) offered(MethodId method) {
  ({List<SymptomId> symptoms, List<EffectId> effects}) give(List<SymptomId> symptoms, [List<EffectId> effects = const []]) =>
      (symptoms: symptoms, effects: [...effects, EffectId.bleedAfterSex]);
  const coil = [EffectId.strings, EffectId.cameOut, EffectId.smellyDischarge, EffectId.fever];
  return switch (method) {
    MethodId.copper => give(const [SymptomId.cramps, SymptomId.backPain], coil),
    MethodId.ius => give(const [SymptomId.cramps, SymptomId.headache, SymptomId.acne, SymptomId.breastTenderness], coil),
    MethodId.implant => give(const [SymptomId.headache, SymptomId.acne], const [EffectId.site]),
    MethodId.injection => give(const [SymptomId.headache], const [EffectId.weightUp, EffectId.lowDrive, EffectId.site]),
    MethodId.pillCombined || MethodId.patch || MethodId.ring => give(const [SymptomId.headache, SymptomId.nausea, SymptomId.breastTenderness]),
    MethodId.pillPop || MethodId.pillUnsure => give(const [SymptomId.acne]),
    _ => give(const []),
  };
}

enum ContraWhat { shot, replace, check, semen, semenLate, patchChange, patchOff, ringIn, ringOut }

class ContraDate extends Equatable {
  const ContraDate({required this.what, required this.date, required this.from, required this.to, required this.signature});

  final ContraWhat what;
  final ISODate date;

  /// The days on which Today shows it.
  final ISODate from;
  final ISODate to;

  /// Changes at each reminder, so that a dismissed row comes back.
  final String signature;

  @override
  List<Object?> get props => [what, date, from, to, signature];
}

List<ContraDate> contraDates(MethodUse? use, ISODate today) {
  if (use == null) return const [];
  final out = <ContraDate>[];
  void add(ContraWhat what, ISODate date, int before, int after, [List<int> steps = const []]) {
    final left = diffDays(date, today);
    final step = steps.where((s) => left <= s).lastOrNull ?? before;
    out.add(ContraDate(what: what, date: date, from: addDays(date, -before), to: addDays(date, after), signature: '$date:$step'));
  }

  final method = use.method;
  if (method == MethodId.injection) add(ContraWhat.shot, shotDue(use), 14, shotGrace(use), const [14, 3, 0]);
  if (use.replaceBy != null && const [MethodId.implant, MethodId.ius, MethodId.copper].contains(method)) {
    add(ContraWhat.replace, use.replaceBy!, 60, 0, const [60, 7]);
  }
  if (method == MethodId.copper && use.checked == null) add(ContraWhat.check, addDays(use.start, 42), 7, 30);
  if (method == MethodId.sterilF) {
    add(ContraWhat.check, addDays(use.start, 7), 3, 3);
    if (use.checked == null) add(ContraWhat.check, addDays(use.start, 42), 7, 30);
  }
  if (method == MethodId.sterilM && use.confirmed == null) {
    final test = addMonths(use.start, 3);
    add(ContraWhat.semen, test, 7, 13);
    add(ContraWhat.semenLate, addDays(test, 14), 0, 3650);
  }
  if (method == MethodId.patch || method == MethodId.ring) {
    final day = diffDays(today, use.start) % 28;
    final changes = method == MethodId.patch
        ? const [
            (0, ContraWhat.patchChange),
            (7, ContraWhat.patchChange),
            (14, ContraWhat.patchChange),
            (21, ContraWhat.patchOff),
            (28, ContraWhat.patchChange),
          ]
        : const [(0, ContraWhat.ringIn), (21, ContraWhat.ringOut), (28, ContraWhat.ringIn)];
    final (on, what) = changes.firstWhere((c) => c.$1 >= day);
    add(what, addDays(today, on - day), 0, 0);
  }
  return out;
}

bool atRisk(DayLog log) => log.intimacy == Intimacy.unprotected || (log.sex?.broke ?? false);

/// The latest day in the last week with a contraception pill not marked, or skipped.
ISODate? missedPill(AppData data, Profile profile, ISODate today) {
  final use = currentUse(profile);
  if (use == null || !(pillMethods.contains(use.method) || use.method == MethodId.chhaya)) return null;
  final mine = data.items.where((i) => i.profileId == profile.id && !(i.archived ?? false)).toList();
  final linked = mine.where((i) => use.itemIds?.contains(i.id) ?? false).toList();
  final pack = packOf(use, mine);
  final items = use.method == MethodId.chhaya ? linked : [?pack];
  for (var n = 0; n <= 7; n++) {
    final date = addDays(today, -n);
    if (date.compareTo(use.start) < 0) break;
    final doses = data.logs.where((l) => l.profileId == profile.id && l.date == date).firstOrNull?.doses ?? const <Dose>[];
    final missed = items.any((item) {
      // An inactive tablet is not a missed pill.
      if (!dueOn(item, date, false) || (item.pack?.type == PackType.p28 && item.start != null && packDay(item, date) > 28 - (item.pack!.inactive ?? 0))) {
        return false;
      }
      final mineToday = doses.where((d) => d.itemId == item.id).toList();
      return mineToday.any((d) => d.skipped ?? false) || (n > 0 && mineToday.isEmpty);
    });
    if (missed) return date;
  }
  return null;
}

List<DayLog> _myLogs(AppData data, Profile profile, ISODate today) => stableSorted(
  data.logs.where((l) => l.profileId == profile.id && l.date.compareTo(today) <= 0 && diffDays(today, l.date) <= 60),
  (a, b) => a.date.compareTo(b.date),
);

/// False where the row must not show: trying for a baby, or a method that covers it.
bool worryApplies(Profile profile, MethodNow? now, ISODate today) {
  if (profile.stage != Stage.cycling || isMinor(profile, today) || (profile.contra?.trying ?? false)) return false;
  if (now == null || now.state == MethodPhase.lapsed) return true;
  final method = now.use.method;
  if (const [MethodId.ius, MethodId.implant, MethodId.copper].contains(method)) return false;
  if (method == MethodId.injection) return now.state == MethodPhase.late;
  return !(const [MethodId.sterilF, MethodId.sterilM].contains(method) && now.use.confirmed != null);
}

class AfterSex extends Equatable {
  const AfterSex({required this.since, this.risk, required this.testFrom, required this.spotting, required this.pill});

  /// Her latest unprotected day or emergency contraception.
  final ISODate since;

  /// The day it was unprotected, for the emergency contraception steps.
  final ISODate? risk;
  final ISODate testFrom;
  final bool spotting;
  final bool pill;

  @override
  List<Object?> get props => [since, risk, testFrom, spotting, pill];
}

/// The pregnancy test date. A period that starts afterwards ends it; spotting does not.
AfterSex? afterSex(AppData data, Profile profile, ISODate today) {
  final logs = _myLogs(data, profile, today);
  final risk = logs.where(atRisk).lastOrNull?.date;
  final pill = logs.where((l) => l.ec == EcKind.pill).lastOrNull?.date;
  final usedPill = pill != null && (risk == null || pill.compareTo(risk) >= 0);
  final since = usedPill ? pill : risk;
  if (since == null) return null;
  final periods = data.periods.where((p) => p.profileId == profile.id).toList();
  if (periods.any((p) => p.start.compareTo(since) > 0)) return null;
  final est = estimate(periods, profile);
  final expected = est.lastStart != null && !est.noDates && est.n >= 3 ? addDays(est.lastStart!, est.m) : null;
  final testFrom = usedPill
      ? addDays(since, 21)
      : expected != null && expected.compareTo(since) >= 0
      ? addDays(expected, 1)
      : addDays(since, 21);
  return AfterSex(
    since: since,
    risk: risk,
    testFrom: testFrom,
    pill: usedPill,
    spotting: logs.any((l) => l.date.compareTo(since) > 0 && l.flow == Flow.spotting),
  );
}

enum EcStep { soon, maybe, over }

/// What to say [days] after the sex: soon (0–3), maybe (4–5), over.
({EcStep step, bool lastDay}) ecStep(int days) => (
  step: days <= 3
      ? EcStep.soon
      : days <= 5
      ? EcStep.maybe
      : EcStep.over,
  lastDay: days == 3 || days == 5,
);

bool hasSexNotes(List<DayLog> logs) => logs.any((l) => l.intimacy != null || l.sex != null || l.ec != null);

DayLog withoutSexNotes(DayLog log) => log.copyWith(intimacy: () => null, sex: () => null, ec: () => null);
