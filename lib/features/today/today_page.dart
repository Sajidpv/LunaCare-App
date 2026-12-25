/// Port of src/app/page.tsx: Today.
library;

import 'dart:async';

import 'package:flutter/widgets.dart' hide Flow;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/navigation.dart';
import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../shared/day_log.dart';
import '../shared/faces.dart';
import '../shared/log_sheet.dart';
import '../weeks/stop_sheets.dart';
import 'cards/check_in_card.dart';
import 'cards/cycle_home.dart';
import 'cards/first_period_card.dart';
import 'cards/health_card.dart';
import 'cards/notices.dart';
import 'cards/pregnancy_home.dart';
import 'cards/preset_offer.dart';
import 'cards/today_list.dart';
import 'cards/trackers.dart';
import 'today_view_model.dart';

class TodayPage extends StatelessWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => TodayViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<TodayViewModel, TodayState>(builder: _page),
  );

  Widget _page(BuildContext context, TodayState s) {
    const trackers = Trackers();
    const top = CheckInCard();
    // Held by the page: stopping removes the pregnancy card that asked for it.
    void stop() {
      final ops = context.read<TodayViewModel>().stopPregnancyOps();
      unawaited(context.run(ops, context.t('today.noted')));
      unawaited(showStopSheet(context));
    }

    return LcPage(
      tab: true,
      wash: true,
      children: [
        TwoColumns(
          first: [
            if (s.pregnant)
              PregnancyHome(onStop: stop, top: top, extra: trackers)
            else if (s.awaitingFirst) ...const [top, FirstPeriodCard()] else ...const [top, CycleHome(extra: trackers)],
            if (!s.pregnant && !s.cycling) trackers,
          ],
          second: [
            if (s.pregnant || s.awaitingFirst) const HealthCard(),
            const _QuickLog(key: ValueKey('quick-log')),
            if (!s.cycling) const Notices(),
            if (s.listShown) const TodayList(),
            const PresetOffer(),
            if (s.firstStage) const _FirstPeriods(),
          ],
        ),
      ],
    );
  }
}

enum _Quick { flow, pain, mood }

/// "How is today?": flow, pain and mood without opening the day's form.
class _QuickLog extends StatefulWidget {
  const _QuickLog({super.key});

  @override
  State<_QuickLog> createState() => _QuickLogState();
}

class _QuickLogState extends LocalState<_QuickLog> {
  late final _open = local<_Quick?>(null);

  void _write(DayLog Function(DayLog log) change) => unawaited(saveDayLog(context, context.read<SessionCubit>().session!.today, change));

  @override
  Widget view(BuildContext context) {
    final session = context.session;
    final log = session.logs.where((l) => l.date == session.today).firstOrNull;
    final open = _open.value;
    return Section(
      index: 1,
      panel: true,
      title: context.t('today.how'),
      children: [
        ActionRow(
          children: [
            for (final q in _Quick.values) LcChip(on: open == q, text: context.t('today.${q.name}'), onTap: () => _open.value = open == q ? null : q),
            LcChip(on: false, text: context.t('today.more'), onTap: () => showLogSheet(context, session.today)),
          ],
        ),
        if (open == _Quick.flow)
          Choice<Flow>(
            label: context.t('log.flow'),
            clearable: true,
            value: log?.flow,
            onChanged: (flow) => _write((l) => l.copyWith(flow: () => flow)),
            options: [for (final f in Flow.values) (f, context.t('flow.${f.name}'))],
          ),
        if (open == _Quick.pain)
          Choice<int>(
            label: context.t('log.pain'),
            clearable: true,
            value: log?.pain,
            onChanged: (pain) => _write((l) => l.copyWith(pain: () => pain)),
            options: painOptions(context),
          ),
        if (open == _Quick.mood)
          Multi<MoodId>(
            label: context.t('log.mood'),
            value: log?.moods ?? const [],
            onChanged: (moods) => _write((l) => l.copyWith(moods: moods)),
            options: moodOptions(context),
          ),
      ],
    );
  }
}

const _facts = ['gaps', 'range', 'bag', 'change', 'adult', 'doctor'];

/// "Good to know": one fact at a time, starting from a different one each day.
class _FirstPeriods extends StatefulWidget {
  const _FirstPeriods();

  @override
  State<_FirstPeriods> createState() => _FirstPeriodsState();
}

class _FirstPeriodsState extends LocalState<_FirstPeriods> {
  late final _index = local(toDay(context.read<SessionCubit>().session!.today) % _facts.length);

  @override
  Widget view(BuildContext context) => Section(
    index: 3,
    panel: true,
    title: context.t('first.title'),
    children: [
      Semantics(liveRegion: true, child: Text(context.t('first.${_facts[_index.value]}'))),
      // Side by side and touching, as two inline boxes are.
      Wrap(
        children: [
          LcButton(context.t('learn.title'), href: Routes.learn, onTap: () => context.open(Routes.learn)),
          LcButton(context.t('first.more'), kind: ButtonKind.plain, onTap: () => _index.value = (_index.value + 1) % _facts.length),
        ],
      ),
    ],
  );
}
