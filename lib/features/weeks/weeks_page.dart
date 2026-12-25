/// Port of src/app/weeks/page.tsx: week by week.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/navigation.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import 'common.dart';
import 'weeks_view_model.dart';

const _source = 'https://www.nhs.uk/best-start-in-life/pregnancy/week-by-week-guide-to-pregnancy/';

class WeeksPage extends StatelessWidget {
  const WeeksPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => WeekViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<WeekViewModel, WeekState>(
      builder: (context, state) => PregPage(title: context.t('pg.pagesTitle'), children: state.baby ? _week(context, state) : _hidden(context)),
    ),
  );

  List<Widget> _hidden(BuildContext context) => [
    Section(
      children: [
        Text(context.t('pg.isHidden')),
        // The stack's gap of 8 and the section's margin of 12 add up here.
        Padding(
          padding: const EdgeInsets.only(top: Space.s2),
          child: LcButton(
            context.t('pg.settings'),
            wide: true,
            href: Routes.settingsView('pregnancy'),
            onTap: () => context.open(Routes.settingsView('pregnancy')),
          ),
        ),
      ],
    ),
  ];

  List<Widget> _week(BuildContext context, WeekState s) {
    final vm = context.read<WeekViewModel>();
    final band = s.band;
    Future<void> hide() async {
      final hidden = context.t('pg.hidden');
      final toast = context.toast;
      if (await context.save(vm.hideOps())) toast(hidden);
    }

    return [
      Semantics(
        header: true,
        liveRegion: true,
        child: Text(
          band == 'w0'
              ? context.t('pg.weekFirst')
              : band == 'w41'
              ? context.t('pg.weekLate')
              : context.t('pg.week', {'n': s.week}),
          style: context.type.statement,
        ),
      ),
      if (s.showSize) Muted(context.t('pg.sizeLine', {'size': context.t('wk.$band.size')})),
      Section(
        children: [
          Text(context.t('wk.$band.baby')),
          if (band == 'w41')
            Text(context.t('pg.past41'), style: context.type.strong)
          else ...[
            Heading(context.t('pg.forYou')),
            if (band == 24) Text(context.t('wk.24.urgent'), style: context.type.strong),
            Text(context.t('wk.$band.you')),
          ],
        ],
      ),
      const Padding(
        padding: EdgeInsets.only(top: Space.s2),
        child: WhenToCall(),
      ),
      Section(children: [Muted(context.t('pg.average'))]),
      Links(
        children: [LcButton(context.t('pg.source'), kind: ButtonKind.plain, href: _source, onTap: () => Device.instance.openLink(Uri.parse(_source)))],
      ),
      ActionRow(
        children: [
          LcButton(context.t('pg.earlier'), onTap: s.week <= 3 ? null : vm.earlier),
          LcButton(context.t('pg.later'), onTap: s.week >= 41 ? null : vm.later),
        ],
      ),
      Section(
        children: [
          Links(
            children: [
              LcButton(context.t('pg.labour'), href: Routes.weeksLabour, onTap: () => context.open(Routes.weeksLabour)),
              LcButton(context.t('pg.hide'), kind: ButtonKind.plain, onTap: hide),
            ],
          ),
        ],
      ),
    ];
  }
}
