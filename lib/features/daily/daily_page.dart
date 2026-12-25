/// Port of src/app/daily/page.tsx: the history of one item of the daily list, and editing the
/// list.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/page.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/motion.dart';
import '../../ui/paths.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../shared/names.dart';
import '../today/preset_sheet.dart';
import 'daily_view_model.dart';
import 'item_title.dart';

class DailyPage extends StatelessWidget {
  const DailyPage({super.key, required this.edit});

  /// Opened at `?view=edit`.
  final bool edit;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => DailyViewModel(context.read<SessionCubit>(), edit: edit),
    child: BlocBuilder<DailyViewModel, DailyState>(builder: _page),
  );

  Widget _page(BuildContext context, DailyState s) {
    final model = context.read<DailyViewModel>();
    return LcPage(
      title: context.t('daily.page'),
      children: [
        ActionRow(
          children: [
            LcChip(on: s.view == DailyView.history, text: context.t('daily.history'), onTap: () => model.show(DailyView.history)),
            LcChip(on: s.view == DailyView.edit, text: context.t('daily.editList'), onTap: () => model.show(DailyView.edit)),
          ],
        ),
        Swap(id: s.view, child: s.view == DailyView.edit ? _EditList(s) : _History(s)),
      ],
    );
  }
}

class _History extends StatelessWidget {
  const _History(this.state);
  final DailyState state;

  @override
  Widget build(BuildContext context) {
    final model = context.read<DailyViewModel>();
    final lang = context.lang;
    final discreet = context.session.prefs.discreet;
    final usual = state.usual;
    String hour(int h) => formatTime('${(h % 24).toString().padLeft(2, '0')}:00', lang);
    return Section(
      index: 0,
      children: [
        LcSelect<String>(
          label: context.t('daily.item'),
          value: state.chosen,
          onChanged: model.choose,
          options: [for (final i in state.all) (i.id, itemName(context, i)), for (final m in state.medicines) (m.id, m.name)],
        ),
        Choice<int>(
          label: context.t('daily.days'),
          value: state.days,
          onChanged: (v) {
            if (v != null) model.setDays(v);
          },
          options: [(7, context.t('daily.last7')), (30, context.t('daily.last30'))],
        ),
        if (usual != null) Text(context.t('daily.usual', {'from': hour(usual.from), 'to': hour(usual.to)})),
        if (state.history.isEmpty)
          Row(
            spacing: Space.s3,
            children: [
              if (!discreet) const Blossom(size: 36),
              Expanded(child: Muted(context.t('daily.historyEmpty'))),
            ],
          ),
        if (state.history.isNotEmpty)
          LcList(
            children: [
              for (final day in state.history)
                LcRow(title: formatDate(day.date, lang, DateStyle.weekdayShortDayMonth), sub: day.times.map((t) => formatTime(t, lang)).join(', ')),
            ],
          ),
      ],
    );
  }
}

class _EditList extends StatelessWidget {
  const _EditList(this.state);
  final DailyState state;

  void _sheet(BuildContext context, RoutineItem? item) {
    final model = context.read<DailyViewModel>();
    unawaited(
      showLcSheet<void>(
        context,
        title: item == null ? context.t('daily.newItem') : itemTitle(context, item),
        body: (_) => BlocProvider.value(value: model, child: _ItemForm(item)),
      ),
    );
  }

  String _shownOn(RoutineItem i) => i.show.days != null
      ? 'daily.weekdays'
      : i.show == RoutineShow.period
      ? 'daily.periodDays'
      : 'daily.everyDay';

  @override
  Widget build(BuildContext context) {
    final model = context.read<DailyViewModel>();
    final items = state.items;
    return Section(
      index: 0,
      children: [
        LcList(children: [for (final (index, item) in items.indexed) _row(context, model, index, item, last: index == items.length - 1)]),
        if (state.full) Muted(context.t('daily.itemLimit')) else LcButton(context.t('daily.newItem'), wide: true, onTap: () => _sheet(context, null)),
        if (!state.pregnant) LcButton(context.t('daily.preset'), wide: true, onTap: () => showPresetSheet(context)),
        if (state.removed.isNotEmpty) ...[
          Heading(context.t('daily.removedHeading')),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s2,
            children: [
              for (final item in state.removed)
                LcButton(
                  context.t('daily.restore', {'name': itemName(context, item)}),
                  onTap: () => context.run([model.restoreOp(item)], context.t('today.noted')),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, DailyViewModel model, int index, RoutineItem item, {required bool last}) {
    final name = itemName(context, item);
    void swap(int by) => unawaited(context.run(model.swapOps(index, by), context.t('today.noted')));
    return ConstrainedBox(
      key: ValueKey(item.id),
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s1),
        child: Row(
          spacing: Space.s3,
          children: [
            Expanded(
              child: Pressable(
                onTap: () => _sheet(context, item),
                shrink: false,
                radius: Radii.cell,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Space.tap),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.s3),
                    child: SizedBox(
                      width: double.infinity,
                      child: TitleSub(title: name, sub: context.t(_shownOn(item))),
                    ),
                  ),
                ),
              ),
            ),
            LcButton.icon(LcIcons.arrowUp, label: context.t('daily.up', {'name': name}), onTap: index == 0 ? null : () => swap(-1)),
            LcButton.icon(LcIcons.arrowDown, label: context.t('daily.down', {'name': name}), onTap: last ? null : () => swap(1)),
          ],
        ),
      ),
    );
  }
}

/// The sheet for one item of the list, or a new one.
class _ItemForm extends StatefulWidget {
  const _ItemForm(this.item);
  final RoutineItem? item;

  @override
  State<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends LocalState<_ItemForm> {
  RoutineItem? get item => widget.item;

  late final _title = local(item == null ? '' : itemTitle(context, item));
  late final _show = local(
    item?.show.days != null
        ? ShowOn.weekdays
        : item?.show == RoutineShow.period
        ? ShowOn.period
        : ShowOn.daily,
  );
  late final _weekdays = local<List<int>>(item?.show.days ?? const []);
  late final _repeat = local(item?.repeat ?? false);

  void _save() {
    final op = context.read<DailyViewModel>().saveOp(
      item,
      title: _title.value,
      builtInName: context.t('daily.${(item?.kind ?? RoutineKind.custom).name}'),
      show: _show.value,
      weekdays: _weekdays.value,
      repeat: _repeat.value,
    );
    unawaited(context.run([op], context.t('today.noted')));
    Navigator.pop(context);
  }

  @override
  Widget view(BuildContext context) {
    final pregnant = context.session.profile.stage == Stage.pregnant;
    final show = _show.value;
    final ready = _title.value.trim().isNotEmpty && !(show == ShowOn.weekdays && _weekdays.value.isEmpty);
    return FormColumn(
      children: [
        LcField(label: context.t('daily.name'), value: _title.value, maxLength: Limits.name, onChanged: (v) => _title.value = v),
        Choice<ShowOn>(
          label: context.t('daily.showOn'),
          value: show,
          onChanged: (v) {
            if (v != null) _show.value = v;
          },
          options: [
            (ShowOn.daily, context.t('daily.everyDay')),
            if (!pregnant) (ShowOn.period, context.t('daily.periodDays')),
            (ShowOn.weekdays, context.t('daily.weekdays')),
          ],
        ),
        Expand(
          open: show == ShowOn.weekdays,
          child: Multi<int>(
            label: context.t('daily.weekdays'),
            value: _weekdays.value,
            onChanged: (v) => _weekdays.value = v,
            // 2023-01-01 was a Sunday.
            options: [for (var d = 0; d < 7; d++) (d, formatDate(addDays('2023-01-01', d), context.lang, DateStyle.weekdayShort))],
          ),
        ),
        LcSwitch(label: context.t('daily.repeat'), value: _repeat.value, onChanged: (v) => _repeat.value = v),
        ActionRow(
          children: [
            if (item case final old?)
              LcButton(
                context.t('daily.remove'),
                onTap: () {
                  unawaited(context.run([context.read<DailyViewModel>().removeOp(old)], context.t('daily.removed')));
                  Navigator.pop(context);
                },
              )
            else
              LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: ready ? _save : null),
          ],
        ),
      ],
    );
  }
}
