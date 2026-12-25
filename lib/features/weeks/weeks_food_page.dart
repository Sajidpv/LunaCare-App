/// Port of src/app/weeks/food/page.tsx.
/// General ideas only. Its own list: nothing from the PMOS food or movement pages.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import 'common.dart';
import 'weeks_view_model.dart';

class WeeksFoodPage extends StatelessWidget {
  const WeeksFoodPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => WeeksFoodViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<WeeksFoodViewModel, ({bool food, int day})>(builder: _page),
  );

  Widget _page(BuildContext context, ({bool food, int day}) s) {
    Widget text(String key) => Text(context.t(key));
    // A list has 16 below it, four more than the space between the other parts.
    Widget list(List<String> keys) => Padding(
      padding: const EdgeInsets.only(bottom: Space.s1),
      child: Bullets([for (final k in keys) context.t(k)]),
    );
    return PregPage(
      title: context.t('pg.food'),
      children: [
        Panel(alert: true, children: [text('pg.general')]),
        if (s.food)
          Section(
            title: context.t('pg.foodTitle'),
            children: [
              text('pg.f1'),
              text('pg.f2'),
              text('pg.f3'),
              list(const ['pg.g1', 'pg.g2', 'pg.g3', 'pg.g4', 'pg.g5']),
              Heading(context.t('pg.dayTitle')),
              text('pg.d${s.day}'),
              text('pg.snacks'),
              Heading(context.t('pg.habitsTitle')),
              text('pg.habits'),
              Heading(context.t('pg.leaveTitle')),
              list(const ['pg.leave1', 'pg.leave2', 'pg.leave3']),
              text('pg.caffeine'),
              text('pg.kitchen'),
            ],
          ),
        Section(
          title: context.t('pg.moveTitle'),
          children: [
            text('pg.moveAsk'),
            Panel(warn: true, children: [text('pg.moveStop')]),
            list(const ['pg.move1', 'pg.move2', 'pg.move3', 'pg.move4']),
          ],
        ),
      ],
    );
  }
}
