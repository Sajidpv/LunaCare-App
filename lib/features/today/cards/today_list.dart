/// Port of src/components/Daily.tsx TodayList: the rows of today's list.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/actions.dart';
import '../../../app/context_actions.dart';
import '../../../app/navigation.dart';
import '../../../app/routes.dart';
import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../core/ids.dart';
import '../../../domain/daily.dart';
import '../../../domain/models.dart';
import '../../../ui/controls.dart';
import '../../../ui/icons.g.dart';
import '../../../ui/layout.dart';
import '../../../ui/local_state.dart';
import '../../../ui/motion.dart';
import '../../../ui/paths.dart';
import '../../../ui/tokens.dart';
import '../../kit/change_sheet.dart';
import '../../shared/names.dart';
import '../entry_sheet.dart';

const _shown = 5;

class TodayList extends StatefulWidget {
  const TodayList({super.key, this.index = 2});

  /// Its place in the entrance of Today's cards; null inside a sheet.
  final int? index;

  @override
  State<TodayList> createState() => _TodayListState();
}

class _TodayListState extends LocalState<TodayList> {
  late final _all = local(false);

  void _add(RoutineItem item, String name) {
    final s = context.read<SessionCubit>().session!;
    final using = s.profile.products?.using ?? const [];
    final change = item.kind == RoutineKind.change;
    if (change && using.length > 1) {
      unawaited(showChangeSheet(context));
      return;
    }
    final time = timeLocal();
    final tick = RoutineTick(id: newId(), profileId: s.profile.id, itemId: item.id, date: s.today, time: time, product: change ? using.firstOrNull : null);
    // The message can outlive this card.
    final root = Navigator.of(context, rootNavigator: true).context;
    unawaited(
      context.run(
        addTick(context.fresh, item, tick),
        context.t('daily.added', {'name': name, 'time': formatTime(time, context.lang)}),
        more: [
          ToastAction(context.t('action.edit'), () {
            if (!root.mounted) return;
            final saved = root.fresh.ticks.where((x) => x.id == tick.id).firstOrNull;
            if (saved != null) unawaited(showTickSheet(root, saved, item: item));
          }),
        ],
      ),
    );
  }

  void _toggleDose(DoseRow row) {
    final time = timeLocal();
    final today = context.read<SessionCubit>().session!.today;
    final ops = setDose(context.fresh, row.medicine, today, row.time, row.taken ? null : time, newId);
    unawaited(
      context.run(ops, row.taken ? context.t('daily.removed') : context.t('daily.added', {'name': row.medicine.name, 'time': formatTime(time, context.lang)})),
    );
  }

  Widget _dose(DoseRow row) {
    final skipped = row.skipped ? ', ${context.t('med.skipped')}' : '';
    return _Line(
      key: ValueKey('${row.medicine.id} ${row.time}'),
      control: _Check(value: row.taken, label: context.t('daily.mark', {'name': row.medicine.name}), onTap: () => _toggleDose(row)),
      body: TitleSub(title: row.medicine.name, sub: '${formatTime(row.at ?? row.time, context.lang)}$skipped'),
    );
  }

  Widget _item(ItemRow row) {
    final ItemRow(:item, :ticks) = row;
    final last = ticks.lastOrNull;
    final name = itemName(context, item);
    final detail = last == null
        ? null
        : [
            if (ticks.length > 1)
              context.t('daily.times', {'n': ticks.length, 'time': formatTime(last.time, context.lang)})
            else
              formatTime(last.time, context.lang),
            if (last.meal case final meal?) context.t('daily.${meal.name}'),
          ].join(', ');
    return _Line(
      key: ValueKey(item.id),
      control: item.repeat
          ? _Add(label: context.t('daily.add', {'name': name}), onTap: () => _add(item, name))
          : _Check(
              value: last != null,
              label: context.t('daily.mark', {'name': name}),
              onTap: () => last != null ? unawaited(context.run(removeTicks(context.fresh, ticks), context.t('daily.removed'))) : _add(item, name),
            ),
      body: last == null
          ? Text(name)
          : Pressable(
              onTap: () => showTickSheet(context, last, item: item),
              shrink: false,
              radius: Radii.cell,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Space.tap),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s3),
                  child: SizedBox(
                    width: double.infinity,
                    child: TitleSub(title: name, sub: detail),
                  ),
                ),
              ),
            ),
    );
  }

  @override
  Widget view(BuildContext context) {
    final AppSession(:data, :profile, :today) = context.session;
    final rows = itemsFor(data, profile, today, today);
    final all = _all.value;
    return Section(
      index: widget.index,
      children: [
        // The link goes under the heading when large text leaves no room beside it.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.s2,
          children: [
            Heading(context.t('daily.title')),
            LcButton(
              context.t('daily.editList'),
              kind: ButtonKind.plain,
              href: '${Routes.daily}?view=edit',
              onTap: () => context.open('${Routes.daily}?view=edit'),
            ),
          ],
        ),
        if (rows.isEmpty) Muted(context.t('daily.listEmpty')),
        if (rows.isNotEmpty)
          Expand(
            open: true,
            child: LcList(
              children: [
                for (final row in all ? rows : rows.take(_shown))
                  switch (row) {
                    DoseRow() => _dose(row),
                    ItemRow() => _item(row),
                  },
              ],
            ),
          ),
        if (rows.length > _shown)
          Links(
            children: [LcButton(context.t(all ? 'action.showLess' : 'action.showAll'), kind: ButtonKind.plain, onTap: () => _all.value = !all)],
          ),
      ],
    );
  }
}

/// `.row`: the box or + on the left, the words beside it.
class _Line extends StatelessWidget {
  const _Line({super.key, required this.control, required this.body});
  final Widget control;
  final Widget body;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 56),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s1),
      child: Row(
        spacing: Space.s3,
        children: [
          control,
          Expanded(child: body),
        ],
      ),
    ),
  );
}

/// A large pill that fills, with a tick, when done.
class _Check extends StatelessWidget {
  const _Check({required this.value, required this.label, required this.onTap});
  final bool value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      checked: value,
      label: label,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.quick),
        width: 56,
        height: Space.tap,
        decoration: BoxDecoration(
          color: value ? c.primary : c.primary.withValues(alpha: 0),
          border: Border.all(color: value ? c.primary : c.control),
          borderRadius: const BorderRadius.all(Radii.pill),
        ),
        child: value
            ? DrawIn(
                duration: Motion.quick,
                builder: (_, t) => CustomPaint(painter: _Tick(c.onPrimary, t)),
              )
            : null,
      ),
    );
  }
}

/// The CSS tick: the right and bottom edges of an 8 by 16 box, turned 45 degrees.
class _Tick extends CustomPainter {
  const _Tick(this.color, this.t);
  final Color color;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2 - 2)
      ..rotate(math.pi / 4);
    final path = Path()
      ..moveTo(-4, 6.5)
      ..lineTo(2.5, 6.5)
      ..lineTo(2.5, -8);
    for (final m in path.computeMetrics()) {
      canvas.drawPath(
        m.extractPath(0, m.length * t),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_Tick old) => old.t != t || old.color != color;
}

/// The + of an item that can be noted many times a day.
class _Add extends StatelessWidget {
  const _Add({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    label: label,
    child: Container(
      width: 56,
      height: Space.tap,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: context.colors.control),
        borderRadius: const BorderRadius.all(Radii.pill),
      ),
      child: const LcIcon(LcIcons.plus),
    ),
  );
}
