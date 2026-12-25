/// Port of src/components/EntrySheet.tsx: change or delete one entry of the list.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/bodysigns.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../daily/entry_view_model.dart';
import '../daily/item_title.dart';
import '../daily/time_field.dart';

Future<void> showTickSheet(BuildContext context, RoutineTick tick, {RoutineItem? item}) {
  final known = item ?? context.fresh.routines.where((r) => r.id == tick.itemId).firstOrNull;
  return _show(context, TickEditing(tick, known), itemTitle(context, known));
}

Future<void> showDoseSheet(
  BuildContext context,
  KitItem medicine, {
  required String scheduled,
  required String at,
  required ISODate date,
  bool skipped = false,
}) => _show(context, DoseEditing(medicine, scheduled: scheduled, at: at, date: date, skipped: skipped), medicine.name);

Future<void> _show(BuildContext context, Editing entry, String name) => showLcSheet<void>(
  context,
  title: context.t('daily.editEntry', {'name': name}),
  body: (_) => BlocProvider(create: (_) => EntryViewModel(entry), child: const _EntryForm()),
);

class _EntryForm extends StatelessWidget {
  const _EntryForm();

  @override
  Widget build(BuildContext context) => BlocBuilder<EntryViewModel, EntryState>(builder: _view);

  Widget _view(BuildContext context, EntryState s) {
    final model = context.read<EntryViewModel>();
    final entry = model.entry;
    final AppSession(:profile, :today) = context.session;
    final kind = model.kind;
    final tick = switch (entry) {
      TickEditing(:final tick) => tick,
      DoseEditing() => null,
    };
    final product = tick?.product;
    final asksAmount = product == ProductId.cup && ((profile.products?.cup?.askAmount ?? false) || tick?.amountMl != null);
    // A teenager is not asked to write down what was eaten.
    final freeText = !(kind == RoutineKind.meal && isTeen(profile, today));
    final change = model.change;

    void close(List<Op> ops, String message) {
      unawaited(context.run(ops, context.t(message)));
      Navigator.pop(context);
    }

    return FormColumn(
      children: [
        TimeField(
          label: context.t('daily.time'),
          value: s.time,
          error: s.future ? context.t('daily.future') : null,
          onChanged: (v) => change((x) => x.copyWith(time: v)),
        ),
        if (tick != null)
          DateField(
            label: context.t('daily.date'),
            value: s.date,
            max: today,
            onChanged: (v) => change((x) => x.copyWith(date: v)),
          ),
        if (kind == RoutineKind.meal)
          Choice<MealId>(
            label: context.t('daily.meal'),
            clearable: true,
            value: s.meal,
            onChanged: (v) => change((x) => x.copyWith(meal: () => v)),
            options: [for (final m in MealId.values) (m, context.t('daily.${m.name}'))],
          ),
        if (model.timed)
          LcField(
            label: context.t('daily.minutes'),
            keyboard: TextInputType.number,
            formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            value: s.minutes,
            onChanged: (v) => change((x) => x.copyWith(minutes: v)),
          ),
        if (tick != null && freeText)
          LcField(
            label: context.t(switch (kind) {
              RoutineKind.meal => 'daily.what',
              RoutineKind.exercise => 'daily.whatExercise',
              _ => 'daily.note',
            }),
            value: s.note,
            maxLength: Limits.tickNote,
            onChanged: (v) => change((x) => x.copyWith(note: v)),
          ),
        if (kind == RoutineKind.change && product != null) ...[
          if (asksAmount)
            LcField(
              label: context.t('prod.amount'),
              keyboard: TextInputType.number,
              maxLength: 3,
              formatters: [FilteringTextInputFormatter.digitsOnly],
              value: s.amount,
              onChanged: (v) => change((x) => x.copyWith(amount: v)),
            ),
          Text(context.t('prod.fact.${product.name}'), style: TextStyle(color: context.colors.muted)),
        ],
        ActionRow(
          children: [
            LcButton(context.t('action.delete'), onTap: () => close(model.remove(context.fresh), 'daily.removed')),
            LcButton(
              context.t('action.save'),
              kind: ButtonKind.primary,
              onTap: () {
                final ops = model.save(context.fresh, today: today, now: timeLocal(), asksAmount: asksAmount);
                if (ops != null) close(ops, 'today.noted');
              },
            ),
          ],
        ),
      ],
    );
  }
}
