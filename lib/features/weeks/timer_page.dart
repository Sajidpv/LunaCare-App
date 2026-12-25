/// Port of src/app/weeks/timer/page.tsx: tightening times.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../data/store.dart';
import '../../domain/pregnancy/tightenings.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import 'common.dart';
import 'timer_view_model.dart';

const double _gap = Space.s2 + Space.s3;

const _words = {Alert.preterm: 'pg.gate', Alert.long: 'pg.alertLong', Alert.six: 'pg.alertSix', Alert.five: 'pg.alertFive'};

class TimerPage extends StatelessWidget {
  const TimerPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => TimerViewModel(context.read<SessionCubit>(), context.read<LunaStore>()),
    child: BlocBuilder<TimerViewModel, TimerState>(
      builder: (context, state) => PregPage(title: context.t('pg.timer'), children: _children(context, state)),
    ),
  );

  List<Widget> _children(BuildContext context, TimerState state) {
    final vm = context.read<TimerViewModel>();
    Widget stack(List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: Space.s8),
      child: FormColumn(gap: _gap, children: children),
    );
    if (state.gated) {
      return [
        stack([
          Text(context.t('pg.gate'), style: context.type.strong),
          const CallButtons(),
          LcButton(context.t('pg.gateOpen'), kind: ButtonKind.plain, wide: true, onTap: vm.openAnyway),
        ]),
      ];
    }
    final alert = state.alert;
    final rows = state.rows;
    String clock(int ms) => formatTime(vm.clock(ms), context.lang);
    return [
      stack([
        TestId(
          'timer-alert',
          key: const Key('timer-alert'),
          child: Semantics(
            container: true,
            liveRegion: alert != null,
            child: Panel(warn: alert != null, alert: alert != null, children: [Text(context.t(alert == null ? 'pg.alertNone' : _words[alert]!))]),
          ),
        ),
        LcButton(context.t(state.on ? 'pg.tStop' : 'pg.tStart'), kind: ButtonKind.primary, wide: true, onTap: !state.on && state.full ? null : vm.tap),
        if (state.on) Text(state.elapsed, style: context.type.title),
        if (state.full) Text(context.t('pg.tFull')),
        if (rows.isNotEmpty) LcButton(context.t('pg.undo'), wide: true, onTap: vm.undo),
      ]),
      if (rows.isNotEmpty)
        // `.list { margin: 0 }` wins over the section's margin in the web app.
        LcList(
          children: [
            for (var i = rows.length - 1; i >= 0; i--)
              LcRow(
                key: ValueKey((rows[i].s, i)),
                title: context.t('pg.tRow', {'time': clock(rows[i].s)}),
                sub: [
                  if (rows[i].e case final end?) context.t('pg.tLength', {'len': span(end - rows[i].s)}),
                  if (i > 0) context.t('pg.tGap', {'gap': span(rows[i].s - rows[i - 1].s)}),
                ].join(', '),
                trailing: LcButton.icon(LcIcons.x, label: context.t('pg.tDelete', {'time': clock(rows[i].s)}), onTap: () => vm.delete(i)),
              ),
          ],
        ),
      Section(children: [Text(context.t('pg.doNotWait'), style: context.type.strong)]),
      const CallButtons(),
      if (rows.isNotEmpty)
        Section(
          children: [
            Links(children: [LcButton(context.t('pg.tNew'), onTap: vm.startNew)]),
          ],
        ),
    ];
  }
}
