/// What was done on one day, in time order; flow, pain and mood follow without a time.
/// Port of src/components/Timeline.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../app/navigation.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/sort.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import '../shared/names.dart';
import '../today/entry_sheet.dart';

/// A row of the day: a tick of her list, or a medicine dose.
typedef _Entry = ({String time, String label, String detail, void Function(BuildContext context)? open});

class Timeline extends StatelessWidget {
  const Timeline({super.key, required this.date});
  final ISODate date;

  /// timeline() of daily.ts, with the words of each row.
  List<_Entry> _entries(BuildContext context, AppData data, String profileId, DayLog? log) {
    final ticks = <_Entry>[
      for (final tick in data.ticks)
        if (tick.profileId == profileId && tick.date == date) _tick(context, tick, data.routines.where((r) => r.id == tick.itemId).firstOrNull),
    ];
    final doses = <_Entry>[for (final d in log?.doses ?? const <Dose>[]) _dose(context, d, data.items.where((m) => m.id == d.itemId).firstOrNull)];
    return stableSorted([...ticks, ...doses], (a, b) => a.time.compareTo(b.time));
  }

  _Entry _tick(BuildContext context, RoutineTick tick, RoutineItem? item) {
    final product = tick.product?.name;
    return (
      time: tick.time,
      label: product == null
          ? itemName(context, item)
          : tick.out == true
          ? '${context.t('prod.$product')}: ${context.t('prod.out')}'
          : context.t('prod.did.$product'),
      detail: [
        if (tick.meal case final meal?) context.t('daily.${meal.name}'),
        ?tick.note,
        if (tick.minutes case final n?) context.t('daily.minutesValue', {'n': n}),
        if (tick.amountMl case final ml?) '$ml mL',
      ].where((s) => s.isNotEmpty).join(', '),
      open: (context) => showTickSheet(context, tick, item: item),
    );
  }

  _Entry _dose(BuildContext context, Dose dose, KitItem? medicine) => (
    time: dose.at ?? dose.time,
    label: medicine?.name ?? context.t('daily.custom'),
    detail: dose.skipped == true ? context.t('med.skipped') : '',
    open: medicine == null
        ? null
        : (context) => showDoseSheet(context, medicine, scheduled: dose.time, at: dose.at ?? dose.time, date: date, skipped: dose.skipped ?? false),
  );

  @override
  Widget build(BuildContext context) {
    final AppSession(:data, :profile, :today) = context.session;
    if (date.compareTo(today) > 0) return const SizedBox.shrink();
    final log = data.logs.where((l) => l.profileId == profile.id && l.date == date).firstOrNull;
    final entries = _entries(context, data, profile.id, log);
    final day = <(String, String)>[
      if (log?.flow case final flow?) ('log.flow', context.t('flow.${flow.name}')),
      if (log?.pain case final pain?) ('log.pain', context.t('pain.$pain')),
      if (log != null && log.moods.isNotEmpty) ('log.mood', log.moods.map((m) => context.t('mood.${m.name}')).join(', ')),
      if (log != null && log.symptoms.isNotEmpty) ('log.symptoms', log.symptoms.map((s) => symptomName(context, s.name)).join(', ')),
      if (log?.note case final note? when note.isNotEmpty) ('log.note', note),
    ];
    final amounts = data.ticks.where((t) => t.profileId == profile.id && t.date == date).map((t) => t.amountMl).nonNulls;

    Widget row(String when, String label, String detail, {bool button = false}) => ConstrainedBox(
      constraints: BoxConstraints(minHeight: button ? Space.tap : 56),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: button ? Space.s3 : Space.s1),
        child: Row(
          crossAxisAlignment: button ? CrossAxisAlignment.baseline : CrossAxisAlignment.center,
          textBaseline: TextBaseline.alphabetic,
          spacing: Space.s3,
          children: [
            ConstrainedBox(
              // Wide text keeps to less than half the row.
              constraints: const BoxConstraints(minWidth: 72, maxWidth: 112),
              child: Text(when, style: context.type.when),
            ),
            Expanded(
              child: TitleSub(title: label, sub: detail.isEmpty ? null : detail),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.s2,
          children: [
            Heading(context.t('daily.timeline')),
            LcButton(context.t('daily.history'), kind: ButtonKind.plain, href: Routes.daily, onTap: () => context.open(Routes.daily)),
          ],
        ),
        if (entries.isEmpty && day.isEmpty) Muted(context.t('daily.timelineEmpty')),
        if (entries.isNotEmpty || day.isNotEmpty)
          LcList(
            children: [
              for (final e in entries)
                Pressable(
                  onTap: () => e.open?.call(context),
                  shrink: false,
                  radius: Radii.cell,
                  child: row(formatTime(e.time, context.lang), e.label, e.detail, button: true),
                ),
              for (final (key, value) in day) MergeSemantics(child: row(context.t(key), value, '')),
            ],
          ),
        if (amounts.isNotEmpty) Muted(context.t('prod.total', {'n': amounts.fold<int>(0, (n, ml) => n + ml)})),
      ],
    );
  }
}
