/// Port of the rules on src/app/calendar/page.tsx: what each date of the month shows.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/sort.dart';
import '../../domain/cycle/chance.dart';
import '../../domain/cycle/clash.dart';
import '../../domain/cycle/common.dart';
import '../../domain/cycle/estimate.dart';
import '../../domain/cycle/method.dart';
import '../../domain/cycle/status.dart';
import '../../domain/models.dart';

/// Nothing at all in discreet mode.
Chance? chanceFor(AppSession s) => s.prefs.discreet ? null : chance(s.periods.toList(), s.profile, s.today, s.data.logs);

/// A level in words. Without counting her method, it is never called a chance of pregnancy.
String levelKey(Chance? value, DayLevel level) =>
    value is ChanceShown && value.cycleOnly && level != DayLevel.period ? 'contra.cycle.${level.name}' : 'chance.${level.name}';

/// A line about a date: a translation key and its values.
class Words extends Equatable {
  const Words(this.key, [this.params = const {}]);
  final String key;
  final Map<String, Object> params;

  @override
  List<Object?> get props => [key, params];
}

class DayView extends Equatable {
  const DayView({
    required this.date,
    this.level,
    this.logged = false,
    this.runStart = false,
    this.runEnd = false,
    this.expected = false,
    this.possible = false,
    this.breakDay = false,
    this.isToday = false,
    this.selected = false,
    this.sex = false,
    this.planned = false,
    this.noted = false,
    this.about = const [],
  });

  final ISODate date;
  final DayLevel? level;

  /// Part of a logged period.
  final bool logged;
  final bool runStart;
  final bool runEnd;
  final bool expected;
  final bool possible;
  final bool breakDay;
  final bool isToday;
  final bool selected;
  final bool sex;
  final bool planned;
  final bool noted;

  /// Everything said about this date, after the date itself.
  final List<Words> about;

  int get number => int.parse(date.substring(8));

  @override
  List<Object?> get props => [date, level, logged, runStart, runEnd, expected, possible, breakDay, isToday, selected, sex, planned, noted, about];
}

typedef Window = ({ISODate center, ISODate from, ISODate to});

class PlanView extends Equatable {
  const PlanView(this.plan, this.result);
  final Plan plan;

  /// Null in pregnancy.
  final ClashResult? result;

  @override
  List<Object?> get props => [plan, result];
}

class CalendarState extends Equatable {
  const CalendarState({
    required this.today,
    required this.selected,
    required this.month,
    required this.header,
    required this.weeks,
    required this.pregnant,
    required this.chance,
    required this.window,
    required this.editable,
    required this.range,
    required this.past,
    required this.plans,
  });

  final ISODate today;
  final ISODate selected;

  /// The first day of the month shown.
  final ISODate month;

  /// The seven dates whose weekdays head the columns.
  final List<ISODate> header;

  /// Null: a day of another month, left empty.
  final List<List<DayView?>> weeks;
  final bool pregnant;
  final Chance? chance;

  /// The next expected period.
  final Window? window;

  /// The period "Change dates" acts on.
  final Period? editable;

  /// The range the selected date falls in, if it is a coming date outside a logged period.
  final Window? range;

  /// The latest twelve, newest first.
  final List<Period> past;
  final List<PlanView> plans;

  DayView get day => weeks.expand((w) => w).nonNulls.firstWhere((d) => d.selected);
  bool get anyPeriod => past.isNotEmpty;

  @override
  List<Object?> get props => [today, selected, month, header, weeks, pregnant, chance, window, editable, range, past, plans];
}

ISODate _monthStart(ISODate d) => '${d.substring(0, 7)}-01';

CalendarState calendarState(AppSession s, ISODate selected) {
  final AppSession(:data, :profile, :prefs, :today) = s;
  final pregnant = profile.stage == Stage.pregnant;
  final periods = s.periods.toList();
  final est = estimate(periods, profile);
  final drawn = periodsSinceRestart(periods, profile).isEmpty
      ? const <({Period period, int from, int to})>[]
      : [for (final p in periods) (period: p, from: toDay(p.start), to: drawnEndDay(p, est.p, today))];
  final windows = pregnant ? const <ForecastWindow>[] : (forecast(est, today)?.windows ?? const <ForecastWindow>[]);
  final daily = chanceFor(s);

  ({Period period, int from, int to})? periodOn(ISODate date) {
    final day = toDay(date);
    return drawn.where((d) => day >= d.from && day <= d.to).firstOrNull;
  }

  bool between(ISODate date, ISODate from, ISODate to) => date.compareTo(from) >= 0 && date.compareTo(to) <= 0;
  bool inCentre(ISODate date, ForecastWindow w) => between(date, w.center, addDays(w.center, est.p - 1));
  bool coming(ISODate date) => date.compareTo(today) >= 0 && periodOn(date) == null;
  // Likely period days; the lighter possible-start range is drawn for the next period only.
  bool isExpected(ISODate date) => coming(date) && windows.any((w) => inCentre(date, w));
  bool isPossible(ISODate date) => coming(date) && !isExpected(date) && windows.isNotEmpty && between(date, windows.first.from, windows.first.to);
  DayLevel? levelOn(ISODate date) => daily is ChanceShown ? daily.on(date) : null;

  final private = !prefs.discreet && !pregnant;
  final method = private ? methodState(profile, periods, today, data.items.where((i) => i.profileId == profile.id).toList()) : null;
  // Break days repeat every 28 from the one found.
  bool breakOn(ISODate date) {
    final b = method?.breakWindow;
    if (b == null || date.compareTo(today) < 0) return false;
    return (toDay(date) - toDay(b.from)) % 28 <= toDay(b.to) - toDay(b.from);
  }

  // The injection and replace-by dates of contraDates (contra.ts).
  final use = private ? currentUse(profile) : null;
  final planned = <({String what, ISODate date})>[
    if (use?.method == MethodId.injection) (what: 'shot', date: shotDue(use!)),
    if (const [MethodId.implant, MethodId.ius, MethodId.copper].contains(use?.method) && use?.replaceBy != null) (what: 'replace', date: use!.replaceBy!),
  ];
  final sexDays = {
    if (private && profile.showIntimacy && (profile.contra?.onCalendar ?? false))
      for (final l in s.logs)
        if (l.intimacy != null || l.sex != null || l.ec != null) l.date,
  };
  final noted = {
    for (final l in s.logs) l.date,
    for (final x in data.ticks)
      if (x.profileId == profile.id) x.date,
  };

  List<Words> describe(ISODate date) {
    final found = periodOn(date);
    final level = levelOn(date);
    final n = found == null ? 0 : toDay(date) - found.from + 1;
    return [
      if (date == today) const Words('calendar.today'),
      if (found != null) Words(isMethodBleed(profile, found.period.start) ? 'contra.bleedDay' : 'calendar.periodDay', {'day': n, 'n': n}),
      if (breakOn(date)) const Words('contra.break'),
      for (final d in planned)
        if (d.date == date) Words('contra.what.${d.what}'),
      if (sexDays.contains(date)) const Words('sex.private'),
      if (isExpected(date)) const Words('calendar.expectedDay'),
      if (isPossible(date)) const Words('calendar.possibleDay'),
      if (level != null && !(found != null && level == DayLevel.period)) Words(levelKey(daily, level)),
      if (noted.contains(date)) const Words('calendar.notes'),
    ];
  }

  final first = _monthStart(selected);
  final lead = (weekday(first) - prefs.weekStart + 7) % 7;
  final start = toDay(first) - lead;
  final length = toDay(_monthStart(addDays(first, 32))) - toDay(first);
  final count = (lead + length + 6) ~/ 7;

  DayView? view(ISODate date) {
    if (date.substring(0, 7) != first.substring(0, 7)) return null;
    final run = periodOn(date);
    final day = toDay(date);
    return DayView(
      date: date,
      level: levelOn(date),
      logged: run != null,
      runStart: run != null && day == run.from,
      runEnd: run != null && day == run.to,
      expected: isExpected(date),
      possible: isPossible(date),
      breakDay: breakOn(date),
      isToday: date == today,
      selected: date == selected,
      sex: sexDays.contains(date),
      planned: planned.any((d) => d.date == date),
      noted: noted.contains(date),
      about: describe(date),
    );
  }

  // An open period still going on covers every day up to today, even past its usual length.
  final state = status(periods, profile, today);
  final current = state is BleedingStatus && between(selected, state.period.start, today) ? state.period : null;

  Window window(ForecastWindow w) => (center: w.center, from: w.from, to: w.to);
  final rangeAt = coming(selected) ? windows.where((w) => between(selected, w.from, w.to) || inCentre(selected, w)).firstOrNull : null;

  return CalendarState(
    today: today,
    selected: selected,
    month: first,
    header: [for (var i = 0; i < 7; i++) fromDay(start + i)],
    weeks: [
      for (var w = 0; w < count; w++) [for (var i = 0; i < 7; i++) view(fromDay(start + w * 7 + i))],
    ],
    pregnant: pregnant,
    chance: daily,
    window: windows.isEmpty ? null : window(windows.first),
    editable: periodOn(selected)?.period ?? current,
    range: rangeAt == null ? null : window(rangeAt),
    past: stableSorted(periods, (a, b) => b.start.compareTo(a.start)).take(12).toList(),
    plans: [
      for (final p in stableSorted(
        data.plans.where((p) => p.profileId == profile.id && p.family != true && p.end.compareTo(today) >= 0),
        (a, b) => a.start.compareTo(b.start),
      ))
        PlanView(p, pregnant ? null : clash((start: p.start, end: p.end), periods, profile, today).result),
    ],
  );
}

class CalendarViewModel extends SessionViewModel<CalendarState> {
  CalendarViewModel(SessionCubit session) : super(session, (s) => calendarState(s, s.today));

  @override
  void onSession(AppSession session) => emit(calendarState(session, state.selected));

  void select(ISODate date) => emit(calendarState(session, date));

  void month(int step) => select(addMonths(state.selected, step));

  void days(int step) => select(addDays(state.selected, step));
}
