/// The app cannot alert while closed, so reminders go to her phone's own calendar. Port of
/// src/components/Reminders.tsx.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/session.dart';
import '../../../app/view_model.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/contra.dart';
import '../../../domain/cycle/estimate.dart';
import '../../../domain/cycle/method.dart';
import '../../../domain/daily.dart';
import '../../../domain/gates.dart';
import '../../../domain/ics.dart';
import '../../../domain/models.dart';
import '../../../platform/device.dart';
import '../../../ui/controls.dart';
import '../../../ui/icons.g.dart';
import '../../../ui/layout.dart';
import '../../../ui/motion.dart';
import '../../../ui/paths.dart';
import '../../../ui/sheet.dart';
import '../../../ui/tokens.dart';
import '../../kit/pack.dart';
import '../../shared/names.dart';
import '../../shared/safety.dart';

/// Meals get no reminder, and in pregnancy neither do pad changes.
List<RoutineItem> _remindable(AppData data, Profile profile) => [
  for (final i in activeItems(data, profile.id))
    if (i.kind != RoutineKind.meal && !(profile.stage == Stage.pregnant && i.kind == RoutineKind.change)) i,
];

class RemindersState extends Equatable {
  const RemindersState({
    required this.next,
    required this.items,
    required this.hasMethodDates,
    required this.has21Pack,
    this.title = '',
    this.expected = false,
    this.medicines = false,
    this.plans = false,
    this.method = false,
    this.times = const {},
    this.message,
  });

  /// The next expected period, if there is an estimate.
  final ForecastWindow? next;

  /// The daily list items that can have a time.
  final List<RoutineItem> items;
  final bool hasMethodDates;

  /// A 21-day pack's events have to be exported again.
  final bool has21Pack;

  final String title;
  final bool expected;
  final bool medicines;
  final bool plans;
  final bool method;

  /// 'HH:MM' by item id.
  final Map<String, String> times;

  /// A translation key.
  final String? message;

  RemindersState copyWith({
    String? title,
    bool? expected,
    bool? medicines,
    bool? plans,
    bool? method,
    Map<String, String>? times,
    String? Function()? message,
  }) => RemindersState(
    next: next,
    items: items,
    hasMethodDates: hasMethodDates,
    has21Pack: has21Pack,
    title: title ?? this.title,
    expected: expected ?? this.expected,
    medicines: medicines ?? this.medicines,
    plans: plans ?? this.plans,
    method: method ?? this.method,
    times: times ?? this.times,
    message: message == null ? this.message : message(),
  );

  @override
  List<Object?> get props => [next, items, hasMethodDates, has21Pack, title, expected, medicines, plans, method, times, message];
}

class RemindersViewModel extends SessionViewModel<RemindersState> {
  RemindersViewModel(SessionCubit session, {this._now = DateTime.now}) : super(session, _read);
  final DateTime Function() _now;

  static List<ContraDate> _dates(AppSession s) =>
      s.profile.stage == Stage.pregnant || adultGate(s.profile, s.today) == Gate.hidden ? const [] : contraDates(currentUse(s.profile), s.today);

  static RemindersState _read(AppSession s) => RemindersState(
    next: s.profile.stage == Stage.pregnant ? null : forecast(estimate(s.periods.toList(), s.profile), s.today)?.windows.firstOrNull,
    items: _remindable(s.data, s.profile),
    hasMethodDates: _dates(s).isNotEmpty,
    has21Pack: s.data.items.any((i) => i.profileId == s.profile.id && i.pack?.type == PackType.p21 && !(i.archived ?? false)),
  );

  /// Her choices stay when her data changes.
  @override
  void onSession(AppSession session) {
    final now = _read(session);
    emit(
      RemindersState(
        next: now.next,
        items: now.items,
        hasMethodDates: now.hasMethodDates,
        has21Pack: now.has21Pack,
        title: state.title,
        expected: state.expected,
        medicines: state.medicines,
        plans: state.plans,
        method: state.method,
        times: state.times,
        message: state.message,
      ),
    );
  }

  void typeTitle(String v) => emit(state.copyWith(title: v));
  void setExpected(bool v) => emit(state.copyWith(expected: v));
  void setMedicines(bool v) => emit(state.copyWith(medicines: v));
  void setPlans(bool v) => emit(state.copyWith(plans: v));
  void setMethod(bool v) => emit(state.copyWith(method: v));
  void setTime(String itemId, String time) => emit(state.copyWith(times: {...state.times, itemId: time}));

  /// What the file will hold. [words] gives the titles, so that none are kept here.
  List<IcsEvent> events(Translate words) {
    final AppSession(:data, :profile, :today) = session;
    final typed = state.title.trim();
    final heading = typed.isEmpty ? words('rem.defaultTitle') : typed;
    final next = state.next;
    return [
      if (state.expected && next != null) expectedPeriodEvent(profile.id, (from: next.from, to: next.to), heading, words('estimate.short')),
      if (state.medicines)
        for (final m in data.items)
          if (m.profileId == profile.id && m.kind == ItemKind.medicine && !(m.archived ?? false)) ...medicineEvents(m, today, heading),
      if (state.plans)
        for (final p in data.plans)
          if (p.profileId == profile.id && p.end.compareTo(today) >= 0) planEvent(p, heading),
      if (state.method)
        for (final d in _dates(session))
          // The title says nothing about the method: her calendar may be seen by others.
          for (final before in switch (d.what) {
            ContraWhat.shot => const [14, 3, 0],
            ContraWhat.replace => const [60, 7],
            _ => const [0],
          })
            if (addDays(d.date, -before).compareTo(today) >= 0)
              IcsEvent(
                uid: 'health-${profile.id}-${d.what.name}-${d.date}-$before@thinkal',
                title: words('contra.healthDate'),
                start: addDays(d.date, -before),
              ),
      for (final item in state.items)
        if (state.times[item.id] case final time? when time.isNotEmpty) listItemEvent(item.id, time, today, heading),
    ];
  }

  Future<void> save(Translate words) async {
    final list = events(words);
    if (list.isEmpty) return emit(state.copyWith(message: () => 'rem.nothing'));
    LockHold.hold();
    var saved = false;
    String? failed;
    try {
      saved = await Device.instance.saveFile('lunacare-reminders.ics', buildIcs(list, _now()), 'text/calendar');
    } on Object {
      failed = 'pin.failed';
    }
    if (!isClosed) emit(state.copyWith(message: () => saved ? 'rem.saved' : failed));
  }
}

class RemindersView extends StatelessWidget {
  const RemindersView({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => RemindersViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<RemindersViewModel, RemindersState>(
      builder: (context, s) {
        final model = context.read<RemindersViewModel>();
        return FormColumn(
          children: [
            Panel(
              warn: true,
              children: [
                Points([context.t('rem.cannot'), context.t('rem.sync')], icon: LcIcons.circleAlert),
              ],
            ),
            Steps([context.t('rem.s1'), context.t('rem.s2'), context.t('rem.s3')]),
            LcField(
              key: const Key('event-title'),
              label: context.t('rem.eventTitle'),
              value: s.title,
              placeholder: context.t('rem.defaultTitle'),
              maxLength: 80,
              onChanged: model.typeTitle,
            ),
            FormColumn(
              gap: 0,
              children: [
                if (s.next != null) LcSwitch(label: context.t('rem.expected'), value: s.expected, onChanged: model.setExpected),
                LcSwitch(label: context.t('rem.medicines'), value: s.medicines, onChanged: model.setMedicines),
                LcSwitch(label: context.t('rem.plans'), value: s.plans, onChanged: model.setPlans),
                if (s.hasMethodDates) LcSwitch(label: context.t('contra.healthDate'), value: s.method, onChanged: model.setMethod),
              ],
            ),
            if (s.next != null) const Safety(),
            if (s.medicines && s.has21Pack) const Reveal(child: ExportAgain()),
            Details(
              marker: true,
              summary: context.t('rem.list'),
              children: [
                FormColumn(
                  children: [
                    for (final item in s.items)
                      _TimeField(
                        key: ValueKey(item.id),
                        label: context.t('rem.timeFor', {'name': itemName(context, item)}),
                        value: s.times[item.id] ?? '',
                        onChanged: (v) => model.setTime(item.id, v),
                      ),
                  ],
                ),
              ],
            ),
            LcButton(context.t('rem.export'), kind: ButtonKind.primary, onTap: () => model.save(context.strings.t)),
            if (s.message != null) Semantics(liveRegion: true, child: Text(context.t(s.message!))),
          ],
        );
      },
    ),
  );
}

/// `<input type="time">`, drawn like the date box of ui/controls.dart. [value] is '' or 'HH:MM'.
class _TimeField extends StatelessWidget {
  const _TimeField({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  Future<void> _pick(BuildContext context) async {
    final start = value.isEmpty ? TimeOfDay.now() : TimeOfDay(hour: int.parse(value.substring(0, 2)), minute: int.parse(value.substring(3)));
    final time = await showTimePicker(context: context, initialTime: start);
    if (time != null) onChanged('${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = value.isEmpty ? '--:--' : value;
    return FieldFrame(
      label: label,
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: () => _pick(context),
              radius: Radii.control,
              shrink: false,
              label: '$label, $shown',
              child: Container(
                constraints: const BoxConstraints(minHeight: Space.tap),
                padding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: Space.s2),
                decoration: BoxDecoration(
                  color: c.sunk,
                  border: Border.all(color: c.control),
                  borderRadius: const BorderRadius.all(Radii.control),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(shown)),
                    const LcIcon(LcIcons.chevronDown, size: 18),
                  ],
                ),
              ),
            ),
          ),
          // An empty time means: leave this one out.
          if (value.isNotEmpty) LcButton.icon(LcIcons.x, label: '${context.t('action.delete')}, $label', onTap: () => onChanged('')),
        ],
      ),
    );
  }
}
