/// Port of src/app/movement/page.tsx.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/bodysigns.dart';
import '../../domain/models.dart';
import '../../domain/movement.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import '../shared/guide.dart';
import 'movement_view_model.dart';
import 'moves.dart';

class MovementPage extends StatelessWidget {
  const MovementPage({super.key});

  @override
  Widget build(BuildContext context) => Guide(
    title: 'move.title',
    content: (mode) => mode == BodyMode.adult
        ? const [_Adult()]
        : [
            const _Stops(),
            Section(children: [Text(context.t('move.teen'))]),
            Text(context.t('move.teenIdeas')),
          ],
  );
}

/// Above every plan and never collapsed.
class _Stops extends StatelessWidget {
  const _Stops();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final box = Container(
      padding: const EdgeInsets.all(Space.s4),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.warnInk, width: 2),
        borderRadius: const BorderRadius.all(Radii.panel),
        boxShadow: c.panelShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s3,
        children: [
          Heading(context.t('move.stopTitle')),
          Text(context.t('move.stopNow'), style: context.type.strong),
          Text(context.t('move.stopDoctor')),
          Text(context.t('move.warmUp')),
          Text(context.t('move.afterIllness')),
        ],
      ),
    );
    // A Section, so that a page that starts with it leaves no extra room above.
    return Section(children: [box]);
  }
}

class _Adult extends StatelessWidget {
  const _Adult();

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => MovementViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<MovementViewModel, MovementState>(
      builder: (context, state) {
        final model = context.read<MovementViewModel>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.t('move.guideline')),
            Text(context.t('move.moderate')),
            Text(context.t('signs.noBest')),
            const _Stops(),
            Section(
              children: [
                Choice<PlanLevel>(
                  label: context.t('move.level'),
                  value: state.level,
                  options: [for (final l in PlanLevel.values) (l, context.t('move.${l.name}'))],
                  onChanged: (v) {
                    if (v != null) context.save(model.setLevel(v));
                  },
                ),
              ],
            ),
            if (state.level == PlanLevel.beginner) Text(context.t('move.beginnerHint')),
            LcList(
              children: [
                for (final (i, day) in state.days.indexed)
                  LcRow(
                    title: context.t('move.${day.id.name}'),
                    // 2024-01-01 was a Monday.
                    sub: formatDate(addDays('2024-01-01', i), context.lang, DateStyle.weekday),
                    trailing: i != state.todayIndex || day.minutes == 0 ? null : _today(context, model, state, day),
                  ),
              ],
            ),
            Section(title: context.t('move.strengthTitle'), children: const [Moves()]),
            Section(children: [Text(context.t('move.rain')), Text(context.t('move.periods'))]),
          ],
        );
      },
    ),
  );

  Widget _today(BuildContext context, MovementViewModel model, MovementState state, PlanDay day) {
    final label = context.t('move.${day.id.name}');
    if (state.noted.contains(label)) return Text(context.t('move.done'));
    return LcButton(
      context.t('action.done'),
      label: context.t('move.markDone', {'name': label}),
      onTap: () => context.run(model.done(context.fresh, day, note: label, time: timeLocal()), context.t('today.noted')),
    );
  }
}
