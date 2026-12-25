/// Port of src/components/preg/Settings.tsx.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../domain/models.dart';
import '../../../ui/controls.dart';
import '../../../ui/sheet.dart';
import '../../../ui/tokens.dart';
import '../../weeks/stop_sheets.dart';
import '../../weeks/weeks_view_model.dart';

class PregSettings extends StatelessWidget {
  const PregSettings({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => PregSettingsViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<PregSettingsViewModel, PregSettingsState>(builder: _view),
  );

  Widget _view(BuildContext context, PregSettingsState s) {
    final vm = context.read<PregSettingsViewModel>();
    Widget toggle(String label, bool value, PregView Function(PregView view, bool on) change) =>
        LcSwitch(label: context.t(label), value: value, onChanged: (on) => context.save(vm.setOps((v) => change(v, on))));
    Future<void> deleteNotes() async {
      final removed = context.t('daily.removed');
      final actions = context.actions;
      final undo = context.t('action.undo');
      final yes = await askLc(
        context,
        title: context.t('set.delPregNotes'),
        body: context.t('set.delPregNotesAsk'),
        confirm: context.t('action.delete'),
        danger: true,
      );
      if (yes) await actions.run(vm.deleteNotesOps(), removed, undo: undo);
    }

    return FormColumn(
      gap: Space.s2,
      children: [
        if (s.pregnant)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              toggle('set.showBaby', s.view.baby, (v, on) => v.copyWith(baby: on)),
              toggle('set.showSizes', s.view.sizes, (v, on) => v.copyWith(sizes: on)),
              toggle('set.showFood', s.view.food, (v, on) => v.copyWith(food: on)),
              toggle('set.showWeek', s.view.week, (v, on) => v.copyWith(week: on)),
            ],
          ),
        LcButton(context.t('set.lossLink'), kind: ButtonKind.plain, wide: true, onTap: () => showLossSheet(context)),
        if (s.hasNotes) LcButton(context.t('set.delPregNotes'), wide: true, onTap: deleteNotes),
      ],
    );
  }
}
