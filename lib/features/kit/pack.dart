/// The pill pack: its fields, its day, and a pill not marked. Never what to do about a miss.
/// Port of src/components/mode/Pack.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/daily.dart';
import '../../domain/medicines.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';

class PackFields extends StatelessWidget {
  const PackFields({super.key, required this.value, required this.onChanged, required this.start, required this.onStart, required this.existing});
  final Pack value;
  final ValueChanged<Pack> onChanged;
  final String start;
  final ValueChanged<String> onStart;

  /// The pack is already saved, so a new one can be begun today.
  final bool existing;

  @override
  Widget build(BuildContext context) {
    final AppSession(:profile, :today) = context.session;
    return FormColumn(
      children: [
        if (profile.stage == Stage.pregnant) Panel(warn: true, children: [Text(context.t('pack.askDoctor'))]),
        Choice<PackType>(
          label: context.t('pack.title'),
          hint: context.t('pack.which'),
          value: value.type,
          onChanged: (type) {
            if (type != null) onChanged(Pack(type: type));
          },
          options: [(PackType.p21, context.t('pack.21')), (PackType.p28, context.t('pack.28')), (PackType.continuous, context.t('pack.cont'))],
        ),
        if (value.type == PackType.continuous) Text(context.t('pack.contNote')),
        if (value.type == PackType.p28)
          Choice<int>(
            label: context.t('pack.inactive'),
            clearable: true,
            value: value.inactive,
            onChanged: (inactive) => onChanged(value.copyWith(inactive: () => inactive)),
            options: const [(7, '7'), (4, '4'), (2, '2')],
          ),
        DateField(label: context.t('pack.first'), value: start, max: today, onChanged: onStart),
        if (existing) LcButton(context.t('pack.today'), onTap: () => onStart(today)),
        Text('${context.t('pack.sick')} ${context.t('pack.missed')}', style: context.type.small),
      ],
    );
  }
}

/// "Day 3 of 28" under the name of a pill in a pack.
class PackDay extends StatelessWidget {
  const PackDay({super.key, required this.item});
  final KitItem item;

  @override
  Widget build(BuildContext context) {
    final today = context.session.today;
    final start = item.start;
    if (start == null || today.compareTo(start) < 0) return const SizedBox.shrink();
    final n = packDay(item, today);
    return Text(n == 28 ? context.t('pack.new') : context.t('pack.day', {'n': n, 'total': 28}), style: context.type.sub.copyWith(color: context.colors.muted));
  }
}

/// Yesterday's pill, when nothing was recorded for it.
class PackNotices extends StatefulWidget {
  const PackNotices({super.key, this.top = 0});

  /// Room above, taken only when there is something to show.
  final double top;

  @override
  State<PackNotices> createState() => _PackNoticesState();
}

class _PackNoticesState extends LocalState<PackNotices> {
  late final _told = local(false);

  @override
  Widget view(BuildContext context) {
    final AppSession(:data, :profile, :today) = context.session;
    final due = [
      if (profile.stage != Stage.pregnant)
        for (final item in data.items)
          if (item.profileId == profile.id)
            if (unmarkedPill(data, item, today) case final date?) (item: item, date: date),
    ];
    final ink = context.colors.warnInk;
    void mark(KitItem item, ISODate date, bool skipped) {
      final time = item.times.firstOrNull ?? '09:00';
      unawaited(context.run(setDose(context.fresh, item, date, time, time, newId, skipped: skipped), context.t('today.noted')));
      if (skipped) _told.value = true;
    }

    final cards = <Widget>[
      for (final (:item, :date) in due)
        Panel(
          key: Key('unmarked-${item.id}'),
          warn: true,
          children: [
            Heading(item.name),
            Text(context.t('pack.unmarked')),
            Links(
              children: [
                LcButton(context.t('pack.took'), color: ink, onTap: () => mark(item, date, false)),
                LcButton(context.t('pack.not'), color: ink, onTap: () => mark(item, date, true)),
              ],
            ),
          ],
        ),
      if (_told.value) Semantics(liveRegion: true, child: Panel(warn: true, children: [Text(context.t('pack.missed'))])),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: widget.top),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Space.s3, children: cards),
    );
  }
}

class ExportAgain extends StatelessWidget {
  const ExportAgain({super.key});

  @override
  Widget build(BuildContext context) => Text(context.t('pack.again'), style: context.type.small);
}
