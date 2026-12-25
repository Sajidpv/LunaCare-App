/// The pregnancy part of Today. Port of src/components/preg/Home.tsx.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/context_actions.dart';
import '../../../app/navigation.dart';
import '../../../app/routes.dart';
import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/cycle/pregnancy.dart';
import '../../../domain/models.dart';
import '../../../domain/pregnancy/weeks.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/tokens.dart';
import '../../shared/profile_fields.dart' show pregnancyRange;
import '../../shared/safety.dart';
import '../../weeks/common.dart';
import '../../weeks/weeks_view_model.dart';

class PregnancyHome extends StatelessWidget {
  const PregnancyHome({super.key, required this.top, this.extra, required this.onStop});

  /// The check-in.
  final Widget top;

  /// The trackers.
  final Widget? extra;

  /// Stops pregnancy mode; Today does it, because this card then goes away.
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => PregnancyHomeViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<PregnancyHomeViewModel, PregnancyHomeState>(builder: _home),
  );

  Widget _home(BuildContext context, PregnancyHomeState s) {
    final progress = s.progress;
    Widget link(String key, String route) => LcButton(context.t(key), href: route, onTap: () => context.open(route));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: Space.s2),
          child: WhenToCall(),
        ),
        top,
        if (progress != null) ..._known(context, s, progress) else ..._dates(context, s),
        if (!s.discreet)
          Section(
            children: [
              Panel(alert: true, children: [Text(context.t('preg.warning'))]),
            ],
          ),
        Section(
          title: context.t('preg.appointments'),
          children: [
            if (s.appointments.isEmpty) Muted(context.t('preg.noAppointments')),
            // There when empty too: the web app's empty list keeps its place.
            LcList(
              children: [for (final a in s.appointments) LcRow(key: ValueKey(a.id), title: a.title, sub: formatRange(a.start, a.end, context.lang))],
            ),
            Links(children: [link('preg.addAppointment', Routes.calendar)]),
          ],
        ),
        ?extra,
        Section(
          children: [
            Links(
              children: [
                if (s.view.baby) link('pg.pagesTitle', Routes.weeks),
                if (progress == null || progress.week >= 16) link('pg.moves', Routes.weeksMoves),
                if (progress == null || progress.week >= 20) link('pg.timer', Routes.weeksTimer) else WhenToCall(label: context.t('pg.timerEarly')),
                link('pg.checks', Routes.weeksChecks),
                link('pg.food', Routes.weeksFood),
                link('nav.medicines', Routes.kit),
                link('nav.visits', Routes.visits),
                link('nav.contacts', Routes.contacts),
              ],
            ),
          ],
        ),
        Section(
          children: [
            Links(children: [LcButton(context.t('preg.stop'), onTap: onStop)]),
          ],
        ),
      ],
    );
  }

  List<Widget> _known(BuildContext context, PregnancyHomeState s, PregnancyProgress progress) {
    final view = s.view;
    final band = weekBand(progress.week);
    Future<void> hideWeek() async {
      final hidden = context.t('pg.hidden');
      final toast = context.toast;
      if (await context.save(context.read<PregnancyHomeViewModel>().hideWeekOps())) toast(hidden);
    }

    return [
      _statement(context, view.week ? context.t('status.pregnant', {'week': progress.week, 'day': progress.day}) : context.t('pg.plainTitle'), Space.s2),
      if (view.week) Muted(context.t('preg.due', {'date': formatDate(progress.dueDate, context.lang, DateStyle.dayMonthYear)})),
      if (view.week && view.baby && !s.discreet)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s6),
          child: _Weeks(past: progress.week),
        ),
      if (view.week) const Safety(),
      if (!view.baby && view.week) LcSwitch(label: context.t('pg.hideWeek'), value: false, onChanged: (_) => hideWeek()),
      if (progress.ageDays >= past41Days) Section(warn: true, children: [Text(context.t('pg.past41'))]),
      if (progress.contactHospital) Section(warn: true, children: [Text(context.t('preg.past'))]),
      if (view.baby && !s.discreet)
        Padding(
          padding: const EdgeInsets.only(top: Space.s8),
          child: Pressable(
            onTap: () => context.open(Routes.weeks),
            href: Routes.weeks,
            radius: Radii.panel,
            shrink: false,
            child: Panel(
              gap: Space.s3,
              children: [
                Text(context.t('pg.thisWeek'), style: context.type.strong),
                Text(context.t('wk.$band.baby')),
                if (band != 'w41') Text(context.t('wk.$band.you')),
              ],
            ),
          ),
        ),
    ];
  }

  /// Without usable dates: they are asked for here.
  List<Widget> _dates(BuildContext context, PregnancyHomeState s) {
    final vm = context.read<PregnancyHomeViewModel>();
    final range = pregnancyRange(s.basis, s.today);
    String name(PregnancyBasis b) => context.t(b == PregnancyBasis.lmp ? 'preg.lmp' : 'preg.dueDate');
    void save() {
      final ops = vm.dateOps();
      if (ops != null) context.run(ops, context.t('today.noted'));
    }

    return [
      _statement(context, context.t(s.hasDates ? 'preg.invalid' : 'preg.dates'), Space.s4),
      Choice<PregnancyBasis>(
        label: context.t('preg.basis'),
        value: s.basis,
        options: [for (final b in PregnancyBasis.values) (b, name(b))],
        onChanged: (b) => vm.choose(b!, ''),
      ),
      const SizedBox(height: Space.s2),
      DateField(label: name(s.basis), value: s.date, min: range.min, max: range.max, onChanged: (d) => vm.choose(s.basis, d)),
      const SizedBox(height: Space.s2),
      LcButton(context.t('action.save'), kind: ButtonKind.primary, wide: true, onTap: s.date.isEmpty ? null : save),
    ];
  }

  Widget _statement(BuildContext context, String text, double below) => Padding(
    padding: EdgeInsets.only(top: Space.s4, bottom: below),
    child: Semantics(header: true, headingLevel: 1, child: Text(text, style: context.type.statement)),
  );
}

/// Forty weeks, those past filled in.
class _Weeks extends StatelessWidget {
  const _Weeks({required this.past});
  final int past;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      image: true,
      label: context.t('weave.pregnancy', {'week': past}),
      child: Row(
        spacing: 2,
        children: [
          for (var i = 0; i < 40; i++)
            Expanded(
              child: Container(
                height: 24,
                decoration: BoxDecoration(
                  color: i < past ? c.primary : null,
                  border: Border.all(color: i < past ? c.primary : c.control),
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
