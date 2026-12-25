/// Settings → Contraception: what the page shows, and the changes it makes.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/ids.dart';
import '../../domain/contra.dart';
import '../../domain/cycle/method.dart';
import '../../domain/gates.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';

/// Always on the method page, not only once something is logged.
List<String> _info(MethodUse use) => [
  for (final key in switch (use.method) {
    MethodId.copper => ['info.copper', if (use.afterBirth ?? false) 'info.ppiucd'],
    MethodId.ius => ['info.ius'],
    MethodId.implant => ['info.implant'],
    MethodId.injection => ['info.injection'],
    MethodId.pillCombined => ['info.combined'],
    MethodId.patch => ['info.patch', 'info.changeLate', 'info.combined'],
    MethodId.ring => ['info.ring', 'info.changeLate', 'info.combined'],
    MethodId.pillPop => ['info.pop'],
    MethodId.chhaya => ['info.chhaya', 'info.chhayaDose', 'info.chhayaLate'],
    MethodId.sterilF => ['info.sterilF'],
    MethodId.sterilM => ['info.sterilM'],
    MethodId.lam => ['info.lam'],
    MethodId.fertilityAware => ['faNote'],
    _ => const <String>[],
  })
    'contra.$key',
];

List<String> _urgent(MethodId method) => [
  for (final key in switch (method) {
    MethodId.copper || MethodId.ius => ['iud', 'strings', 'outside'],
    MethodId.implant || MethodId.sterilF || MethodId.sterilM => ['outside'],
    MethodId.pillCombined || MethodId.pillUnsure || MethodId.patch || MethodId.ring => ['leg'],
    _ => const <String>[],
  })
    'contra.urgent.$key',
];

String? _afterStopping(MethodId method) {
  final key = switch (method) {
    MethodId.condom => 'condom',
    MethodId.pillCombined || MethodId.patch || MethodId.ring => 'pillCombined',
    MethodId.pillPop || MethodId.pillUnsure => 'pillPop',
    MethodId.chhaya => 'chhaya',
    MethodId.injection => 'injection',
    MethodId.implant => 'implant',
    MethodId.ius || MethodId.copper => 'ius',
    MethodId.sterilF || MethodId.sterilM => 'ster',
    _ => null,
  };
  return key == null ? null : 'contra.after.$key';
}

/// The method in use now, as the page words it.
class CurrentMethod extends Equatable {
  const CurrentMethod({
    required this.use,
    required this.shot,
    required this.dates,
    required this.missed,
    required this.line,
    required this.info,
    required this.urgent,
    required this.after,
    required this.offerCheck,
    required this.offerStringReminder,
    required this.addPack,
    required this.offerChhaya,
  });
  final MethodUse use;

  /// The next injection.
  final ISODate? shot;
  final List<ContraDate> dates;
  final bool missed;
  final MethodLine? line;
  final List<String> info;
  final List<String> urgent;
  final String? after;

  /// "Check-up done".
  final bool offerCheck;

  /// The switch for the strings reminder.
  final bool offerStringReminder;

  /// A pill, and no pack in Kit yet.
  final bool addPack;

  /// "Add the two reminders to Kit".
  final bool offerChhaya;

  @override
  List<Object?> get props => [use, shot, dates, missed, line, info, urgent, after, offerCheck, offerStringReminder, addPack, offerChhaya];
}

enum MethodGate { discreet, adults, paused, ask, open }

class MethodState extends Equatable {
  const MethodState({
    required this.gate,
    this.deviceInPregnancy = false,
    this.current,
    this.hormonal = false,
    this.worry = false,
    this.show = false,
    this.showIntimacy = false,
    this.onCalendar = false,
    this.trying = false,
    this.past = const [],
  });
  final MethodGate gate;
  final bool deviceInPregnancy;
  final CurrentMethod? current;
  final bool hormonal;
  final bool worry;
  final bool show;
  final bool showIntimacy;
  final bool onCalendar;
  final bool trying;

  /// Newest first.
  final List<MethodUse> past;

  @override
  List<Object?> get props => [gate, deviceInPregnancy, current, hormonal, worry, show, showIntimacy, onCalendar, trying, past];
}

MethodState _read(AppSession s) {
  final AppSession(:data, :profile, :today) = s;
  if (s.prefs.discreet) return const MethodState(gate: MethodGate.discreet);
  final gate = adultGate(profile, today);
  if (gate == Gate.hidden) return const MethodState(gate: MethodGate.adults);
  final contra = profile.contra;
  if (profile.stage == Stage.pregnant) {
    const inside = [MethodId.implant, MethodId.ius, MethodId.copper, MethodId.sterilF, MethodId.sterilM];
    return MethodState(gate: MethodGate.paused, deviceInPregnancy: inside.contains(contra?.uses.lastOrNull?.method));
  }
  if (gate == Gate.ask) return const MethodState(gate: MethodGate.ask);
  final items = data.items.where((i) => i.profileId == profile.id).toList();
  final now = methodState(profile, s.periods.toList(), today, items);
  CurrentMethod? current;
  if (now != null) {
    final use = now.use;
    final method = use.method;
    current = CurrentMethod(
      use: use,
      shot: method == MethodId.injection ? shotDue(use) : null,
      dates: [
        for (final d in contraDates(use, today))
          if (d.what != ContraWhat.shot && d.what != ContraWhat.semenLate) d,
      ],
      missed: missedPill(data, profile, today) != null,
      line: methodLine(use, now.state),
      info: _info(use),
      urgent: _urgent(method),
      after: _afterStopping(method),
      offerCheck: (method == MethodId.copper || method == MethodId.sterilF) && use.checked == null && today.compareTo(addDays(use.start, 7)) >= 0,
      offerStringReminder: iudMethods.contains(method) && !((use.afterBirth ?? false) && today.compareTo(addDays(use.start, 42)) < 0),
      addPack: pillMethods.contains(method) && packOf(use, items) == null && !items.any((i) => i.when == Schedule.pack && !(i.archived ?? false)),
      offerChhaya: method == MethodId.chhaya && !items.any((i) => (use.itemIds?.contains(i.id) ?? false) && !(i.archived ?? false)),
    );
  }
  return MethodState(
    gate: MethodGate.open,
    current: current,
    hormonal: profile.hormonal,
    worry: worryApplies(profile, now, today),
    show: contra?.show ?? false,
    showIntimacy: profile.showIntimacy,
    onCalendar: contra?.onCalendar ?? false,
    trying: contra?.trying ?? false,
    past: [
      for (final u in (contra?.uses ?? const <MethodUse>[]).reversed)
        if (u != now?.use) u,
    ],
  );
}

class MethodViewModel extends SessionViewModel<MethodState> {
  MethodViewModel(SessionCubit session) : super(session, _read);

  Profile get _profile => session.profile;

  List<Op> setContra({bool? show, bool? adult, bool? trying, bool? onCalendar}) => [
    Put(withContra(_profile, show: show, adult: adult, trying: trying, onCalendar: onCalendar)),
  ];

  Profile withSexNotes(bool on) => _profile.copyWith(showIntimacy: on);

  List<Op> stop() => [Put(stopMethod(_profile, session.today))];

  List<Op> _update(MethodUse use) => [Put(updateUse(_profile, use))];

  List<Op> shotToday() {
    final use = state.current!.use;
    final today = session.today;
    final shots = [...?use.shots?.where((s) => s != today), today];
    return _update(use.copyWith(shots: () => shots.length > 80 ? shots.sublist(shots.length - 80) : shots, due: () => null));
  }

  /// The check-up, and for breastfeeding "one of these is no longer true".
  List<Op> checked() => _update(state.current!.use.copyWith(checked: () => session.today));

  List<Op> confirmed(bool on) => _update(state.current!.use.copyWith(confirmed: () => on ? session.today : null));

  List<Op> strings(bool on) => _update(state.current!.use.copyWith(strings: () => on ? true : null));

  /// Chhaya: twice a week for three months, then weekly on the first of those days.
  List<Op> addChhaya() {
    final use = state.current!.use;
    final weekly = addMonths(use.start, 3);
    final day = weekday(use.start);
    KitItem item(ISODate from, List<int> days, [ISODate? end]) => KitItem(
      id: newId(),
      profileId: _profile.id,
      kind: ItemKind.medicine,
      name: 'Chhaya',
      times: const ['09:00'],
      when: Schedule.weekdays,
      days: days,
      start: from,
      purpose: Purpose.contraception,
      end: end,
    );
    final made = [
      item(use.start, [day, (day + 3) % 7]..sort(), addDays(weekly, -1)),
      item(weekly, [day]),
    ];
    return [
      for (final value in made) Put(value),
      ..._update(use.copyWith(itemIds: () => [for (final i in made) i.id])),
    ];
  }
}
