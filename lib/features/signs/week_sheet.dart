/// The weekly check-in sheet of src/app/signs/page.tsx.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/bodysigns.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/sheet.dart';
import 'week_view_model.dart';

Future<void> showWeekSheet(BuildContext context) => showLcSheet<void>(
  context,
  title: context.t('signs.checkIn'),
  body: (_) => BlocProvider(create: (context) => WeekViewModel(context.read<SessionCubit>()), child: const _WeekForm()),
);

class _WeekForm extends StatelessWidget {
  const _WeekForm();

  @override
  Widget build(BuildContext context) {
    final vm = context.read<WeekViewModel>();
    final form = context.watch<WeekViewModel>().state;
    final session = context.session;
    final content = visibleContent(session.profile, session.today);
    final listed = vm.listedMinutes;
    String range((num, num) r) => context.t('log.range', {'min': r.$1, 'max': r.$2});
    List<(int, String)> levels(String key) => [for (var l = 0; l < 3; l++) (l, context.t('signs.$key$l'))];

    return FormColumn(
      children: [
        Muted(context.t('signs.checkInHint')),
        LcSelect<ISODate>(
          label: context.t('signs.week'),
          value: form.week,
          onChanged: vm.setWeek,
          options: [
            for (final w in vm.weeks) (w, context.t('signs.weekOf', {'date': formatDate(w, context.lang)})),
          ],
        ),
        // A new set of fields for each week, so none keeps another week's text.
        KeyedSubtree(
          key: ValueKey(form.week),
          child: FormColumn(
            children: [
              for (final sign in content.signs)
                Choice<int>(
                  key: ValueKey(sign),
                  label: context.t('signs.${wireOf(sign)}'),
                  hint: context.t(sign == SignId.acne ? 'signs.relative' : 'signs.${wireOf(sign)}Hint'),
                  clearable: true,
                  value: form.signs[sign],
                  onChanged: (v) => vm.setSign(sign, v),
                  options: levels('level'),
                ),
              Choice<int>(
                label: context.t('signs.sleepy'),
                clearable: true,
                value: form.sleepy,
                onChanged: (v) => vm.change(form.copyWith(sleepy: () => v)),
                options: levels('sleepy'),
              ),
              if (content.meals)
                Multi<MealHabit>(
                  label: context.t('signs.meals'),
                  value: form.meals,
                  onChanged: (v) => vm.change(form.copyWith(meals: v)),
                  options: [for (final m in MealHabit.values) (m, context.t('signs.meal.${wireOf(m)}'))],
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LcStepper(
                    label: context.t('signs.otherMin'),
                    value: form.otherMin,
                    onChanged: (v) => vm.change(form.copyWith(otherMin: () => v)),
                    step: 10,
                    min: 0,
                    max: 3000,
                  ),
                  if (listed > 0) Muted(context.t('signs.listMin', {'n': listed})),
                ],
              ),
              if (content.meals)
                LcStepper(
                  label: context.t('signs.strength'),
                  value: form.strength,
                  onChanged: (v) => vm.change(form.copyWith(strength: () => v)),
                  min: 0,
                  max: 7,
                ),
              if (content.weight)
                LcField(
                  label: context.t('signs.weight'),
                  keyboard: const TextInputType.numberWithOptions(decimal: true),
                  value: form.weight,
                  error: form.badWeight ? range(Limits.weightKg) : null,
                  onChanged: (v) => vm.change(form.copyWith(weight: v)),
                ),
              if (content.waist)
                LcField(
                  label: context.t('signs.waist'),
                  keyboard: const TextInputType.numberWithOptions(decimal: true),
                  value: form.waist,
                  error: form.badWaist ? range(Limits.waistCm) : null,
                  onChanged: (v) => vm.change(form.copyWith(waist: v)),
                ),
            ],
          ),
        ),
        ActionRow(
          children: [
            LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(
              context.t('action.save'),
              kind: ButtonKind.primary,
              onTap: () {
                final ops = vm.submit();
                if (ops == null) return;
                context.run(ops, context.t('today.noted'));
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ],
    );
  }
}
