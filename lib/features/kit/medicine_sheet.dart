/// The sheets of Kit: a medicine or supply, its history, and something bought. Port of
/// `ItemSheet`, `History` and `PurchaseSheet` of src/app/kit/page.tsx.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/kit.dart';
import '../../domain/limits.dart';
import '../../domain/medicines.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../daily/time_field.dart';
import '../method/pack_method.dart';
import 'kit_view_model.dart';
import 'pack.dart';

final _digits = [FilteringTextInputFormatter.digitsOnly];

Future<void> showItemSheet(BuildContext context, {KitItem? item, required ItemKind kind}) {
  final session = context.read<SessionCubit>().session!;
  return showLcSheet<void>(
    context,
    title: item != null ? context.t('kit.editItem', {'name': item.name}) : context.t(kind == ItemKind.medicine ? 'kit.addMedicine' : 'kit.addSupply'),
    body: (_) => BlocProvider(
      create: (_) => ItemFormViewModel(session, item: item, kind: kind),
      child: BlocBuilder<ItemFormViewModel, ItemForm>(builder: (context, form) => _ItemFields(form)),
    ),
  );
}

class _ItemFields extends StatelessWidget {
  const _ItemFields(this.form);
  final ItemForm form;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<ItemFormViewModel>();
    final session = context.session;
    final AppSession(:data, :profile, :today) = session;
    final lang = context.lang;
    String t(String key, [Params params = const {}]) => context.t(key, params);
    final item = vm.item;
    final medicine = vm.kind == ItemKind.medicine;
    final pregnant = profile.stage == Stage.pregnant;
    final change = data.routines.where((r) => r.profileId == profile.id && r.kind == RoutineKind.change).firstOrNull;
    final max = ItemForm.maxDate(today);

    Future<void> save() async {
      final (:ops, :ask, :start) = vm.save(session);
      unawaited(context.run(ops, t('today.noted')));
      if (ask != null) await showPackMethodSheet(context, itemId: ask, start: start);
      if (context.mounted) Navigator.pop(context);
    }

    void remove() {
      unawaited(context.run(vm.removeOps(session), t('daily.removed')));
      Navigator.pop(context);
    }

    return FormColumn(
      children: [
        LcField(
          label: t('kit.name'),
          value: form.name,
          maxLength: Limits.name,
          onChanged: (v) => vm.set((f) => f.copyWith(name: v)),
        ),
        if (medicine) ...[
          LcField(
            label: t('kit.dose'),
            value: form.dose,
            maxLength: Limits.name,
            onChanged: (v) => vm.set((f) => f.copyWith(dose: v)),
          ),
          Muted('${t('kit.noAdvice')} ${t('med.yours')}'),
          Choice<Purpose>(
            label: t('med.for'),
            clearable: true,
            value: form.purpose,
            onChanged: vm.setPurpose,
            options: [
              for (final p in Purpose.values)
                if (p != Purpose.contraception || !pregnant || item?.purpose == p) (p, t('med.for.${p.name}')),
            ],
          ),
          if (form.purpose == Purpose.other)
            LcField(
              label: t('med.forText'),
              value: form.forText,
              maxLength: Limits.name,
              onChanged: (v) => vm.set((f) => f.copyWith(forText: v)),
            ),
          LcField(
            label: t('med.prescriber'),
            value: form.prescriber,
            maxLength: Limits.place,
            onChanged: (v) => vm.set((f) => f.copyWith(prescriber: v)),
          ),
          Choice<Schedule>(
            label: t('med.schedule'),
            value: form.when,
            onChanged: (v) {
              if (v != null) vm.set((f) => f.copyWith(when: v));
            },
            options: [
              for (final s in Schedule.values)
                if ((s != Schedule.period || !pregnant || item?.when == s) && (s != Schedule.pack || form.purpose == Purpose.contraception))
                  (s, t('med.s.${s.name}')),
            ],
          ),
          if (form.when == Schedule.weekdays)
            Multi<int>(
              label: t('med.days'),
              value: form.days,
              onChanged: (v) => vm.set((f) => f.copyWith(days: v)),
              options: [for (var d = 0; d < 7; d++) (d, formatDate('2026-11-0${d + 1}', lang, DateStyle.weekdayShort))],
            ),
          if (form.when == Schedule.interval)
            LcField(
              label: t('med.every'),
              value: form.every,
              keyboard: TextInputType.number,
              formatters: _digits,
              onChanged: (v) => vm.set((f) => f.copyWith(every: v)),
            ),
          if (form.when == Schedule.pack)
            PackFields(
              value: form.pack,
              onChanged: (v) => vm.set((f) => f.copyWith(pack: v)),
              start: form.start,
              onStart: (v) => vm.set((f) => f.copyWith(start: v)),
              existing: item != null,
            )
          else
            DateField(
              label: t('med.start'),
              value: form.start,
              max: max,
              onChanged: (v) => vm.set((f) => f.copyWith(start: v)),
            ),
          DateField(
            label: t('med.end'),
            value: form.end,
            min: form.start.isEmpty ? minDate : form.start,
            max: max,
            onChanged: (v) => vm.set((f) => f.copyWith(end: v)),
          ),
          Choice<FoodTiming>(
            label: t('med.food'),
            clearable: true,
            value: form.food,
            onChanged: (v) => vm.set((f) => f.copyWith(food: () => v)),
            options: [for (final x in FoodTiming.values) (x, t('med.${x.name}'))],
          ),
          if (form.when != Schedule.asNeeded) ...[
            for (final (i, time) in form.times.indexed)
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: Space.s2,
                children: [
                  Expanded(
                    child: TimeField(
                      label: t('kit.time', {'n': i + 1}),
                      value: time,
                      onChanged: (v) => vm.set((f) => f.copyWith(times: [for (final (j, x) in f.times.indexed) j == i ? v : x])),
                    ),
                  ),
                  if (form.times.length > 1)
                    LcButton.icon(
                      LcIcons.x,
                      label: t('kit.removeTime', {'n': i + 1}),
                      onTap: () => vm.set(
                        (f) => f.copyWith(
                          times: [
                            for (final (j, x) in f.times.indexed)
                              if (j != i) x,
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            if (form.times.length < 12) LcButton(t('kit.addTime'), onTap: () => vm.set((f) => f.copyWith(times: [...f.times, '']))),
          ],
          if (item != null) LcButton(t('med.history'), kind: ButtonKind.plain, onTap: () => _showHistory(context, item)),
        ],
        LcField(
          label: t(medicine ? 'kit.stock' : 'kit.count'),
          value: form.stock,
          keyboard: TextInputType.number,
          formatters: _digits,
          onChanged: (v) => vm.set((f) => f.copyWith(stock: v)),
        ),
        LcField(
          label: t(medicine ? 'med.lowAt' : 'kit.lowAt'),
          value: form.lowAt,
          keyboard: TextInputType.number,
          formatters: _digits,
          onChanged: (v) => vm.set((f) => f.copyWith(lowAt: v)),
        ),
        if (!medicine && change != null && !pregnant)
          LcSwitch(
            label: t('kit.linkChange'),
            value: form.linked,
            onChanged: (v) => vm.set((f) => f.copyWith(linked: v)),
          ),
        ActionRow(
          children: [
            if (item != null) LcButton(t('action.delete'), onTap: remove) else LcButton(t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(t('action.save'), kind: ButtonKind.primary, onTap: form.valid(vm.kind, today) ? save : null),
          ],
        ),
      ],
    );
  }
}

/// The last 90 doses of one medicine.
Future<void> _showHistory(BuildContext context, KitItem item) => showLcSheet<void>(
  context,
  title: '${context.t('med.history')}: ${item.name}',
  body: (context) {
    final rows = doseHistory(context.session.data, item).take(90).toList();
    final lang = context.lang;
    return FormColumn(
      children: [
        if (rows.isEmpty)
          Text(context.t('med.noHistory'))
        else
          LcList(
            children: [
              for (final row in rows)
                LcRow(
                  title: '${formatDate(row.date, lang)}, ${formatTime(row.dose.at ?? row.dose.time, lang)}',
                  trailing: Text(context.t(row.dose.skipped == true ? 'med.skipped' : 'med.taken')),
                ),
            ],
          ),
      ],
    );
  },
);

Future<void> showPurchaseSheet(BuildContext context) => showLcSheet<void>(context, title: context.t('kit.addPurchase'), body: (_) => const _Purchase());

class _Purchase extends StatefulWidget {
  const _Purchase();

  @override
  State<_Purchase> createState() => _PurchaseState();
}

class _PurchaseState extends LocalState<_Purchase> {
  late final _label = local('');
  late final _amount = local('');
  late final _date = local<String>(context.read<SessionCubit>().session!.today);
  late final _error = local<String?>(null);

  void _save() {
    final AppSession(:profile, :today) = context.read<SessionCubit>().session!;
    final paise = parseRupees(_amount.value);
    if (paise == null) {
      _error.value = context.t('kit.badAmount');
      return;
    }
    final date = _date.value;
    if (date.isEmpty || date.compareTo(today) > 0) return;
    unawaited(context.run([Put(Purchase(id: newId(), profileId: profile.id, date: date, label: _label.value.trim(), paise: paise))], context.t('today.noted')));
    Navigator.pop(context);
  }

  @override
  Widget view(BuildContext context) => FormColumn(
    children: [
      LcField(label: context.t('kit.label'), value: _label.value, maxLength: Limits.name, onChanged: (v) => _label.value = v),
      LcField(
        label: context.t('kit.amount'),
        value: _amount.value,
        error: _error.value,
        keyboard: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (v) => _amount.value = v,
      ),
      DateField(label: context.t('daily.date'), value: _date.value, max: context.session.today, onChanged: (v) => _date.value = v),
      ActionRow(
        children: [
          LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
          LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: _label.value.trim().isEmpty || _amount.value.isEmpty ? null : _save),
        ],
      ),
    ],
  );
}
