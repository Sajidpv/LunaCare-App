/// Today: the method line, its due dates, and what follows an unprotected day.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../domain/contra.dart';
import '../../domain/cycle/method.dart';
import '../../domain/gates.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';

class MethodLineCard extends Equatable {
  const MethodLineCard({required this.method, required this.missed, required this.line, required this.shots});
  final MethodId method;
  final bool missed;
  final MethodLine? line;

  /// Next injection dates.
  final List<ISODate> shots;

  @override
  List<Object?> get props => [method, missed, line, shots];
}

class MethodTodayState extends Equatable {
  const MethodTodayState({
    this.due = const [],
    this.line,
    this.stringCheck = false,
    this.worry,
    this.spotting = false,
    this.askMethod = false,
    this.testFrom,
    this.couldAsk = false,
  });
  final List<ContraDate> due;
  final MethodLineCard? line;
  final bool stringCheck;

  /// The day "Worried about pregnancy?" is about.
  final ISODate? worry;
  final bool spotting;
  final bool askMethod;

  /// Set while the pregnancy test notice is shown.
  final ISODate? testFrom;
  final bool couldAsk;

  @override
  List<Object?> get props => [due, line, stringCheck, worry, spotting, askMethod, testFrom, couldAsk];
}

MethodTodayState _read(AppSession s) {
  final AppSession(:data, :profile, :today, :prefs) = s;
  final periods = s.periods.toList();
  final items = data.items.where((i) => i.profileId == profile.id).toList();
  final now = methodState(profile, periods, today, items);
  final gate = adultGate(profile, today);
  if (profile.stage != Stage.cycling || gate == Gate.hidden) return const MethodTodayState();

  final due = [
    for (final d in contraDates(now?.use, today))
      if (today.compareTo(d.from) >= 0 && today.compareTo(d.to) <= 0 && profile.dismissed['due:${d.what.name}'] != d.signature) d,
  ];
  // Discreet mode shows that a date is due, and nothing about what it is.
  if (prefs.discreet) return MethodTodayState(due: due);

  final show = (profile.contra?.show ?? false) && now != null;
  final line = show ? methodLine(now.use, now.state) : null;
  final missed = show ? missedPill(data, profile, today) : null;
  final after = gate == Gate.ok || profile.showIntimacy ? afterSex(data, profile, today) : null;
  final event = after?.since ?? missed;
  final row = event != null && worryApplies(profile, now, today) && diffDays(today, event) <= 7 && profile.dismissed['ec'] != event;
  final test =
      after != null &&
      !(profile.contra?.trying ?? false) &&
      today.compareTo(after.testFrom) >= 0 &&
      diffDays(today, after.testFrom) <= 14 &&
      profile.dismissed['test'] != after.testFrom;
  bool said(String key) => profile.dismissed[key]?.isNotEmpty ?? false;
  final ask =
      currentUse(profile) == null &&
      !said('askMethod') &&
      (profile.hormonal || ((profile.contra?.uses.isNotEmpty ?? false) && profile.pastPregnancies.isNotEmpty));
  bool ago(ISODate date, int days) => diffDays(today, date) >= 0 && diffDays(today, date) <= days;
  final periodEnded = periods.any((p) => p.end != null && ago(p.end!, 3));
  // Who has no forecast to be late for is asked before the warning for a pregnancy outside the womb.
  final couldAsk =
      now != null &&
      now.period == PeriodKind.none &&
      (now.use.method == MethodId.implant || now.use.method == MethodId.ius) &&
      s.logs.any((l) => ago(l.date, 6) && ((l.pain ?? 0) >= 2 || l.symptoms.contains(SymptomId.pelvicPain) || l.flow == Flow.spotting)) &&
      !said('couldPregnant');

  return MethodTodayState(
    due: due,
    line: show && (line != null || now.chance == ChanceKind.line)
        ? MethodLineCard(
            method: now.use.method,
            missed: missed != null,
            line: line,
            shots: now.use.method == MethodId.injection && now.state != MethodPhase.lapsed ? [for (final d in contraDates(now.use, today)) d.date] : const [],
          )
        : null,
    stringCheck: show && (now.use.strings ?? false) && periodEnded && !((now.use.afterBirth ?? false) && diffDays(today, now.use.start) < 42),
    worry: row ? event : null,
    spotting: after?.spotting ?? false,
    askMethod: ask && gate == Gate.ok,
    testFrom: test ? after.testFrom : null,
    couldAsk: couldAsk,
  );
}

class MethodTodayViewModel extends SessionViewModel<MethodTodayState> {
  MethodTodayViewModel(SessionCubit session) : super(session, _read);

  List<Op> dismiss(String id, String signature) => [
    Put(session.profile.copyWith(dismissed: {...session.profile.dismissed, id: signature})),
  ];
}
