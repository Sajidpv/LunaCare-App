/// Today's notices: at most two, and every doctor flag among them comes first.
/// Port of src/components/Notices.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../../app/context_actions.dart';
import '../../../app/navigation.dart';
import '../../../app/routes.dart';
import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/cycle/clash.dart';
import '../../../domain/cycle/flags.dart';
import '../../../domain/daily.dart';
import '../../../domain/kit.dart';
import '../../../domain/models.dart';
import '../../../domain/ops.dart';
import '../../../domain/visits.dart';
import '../../../platform/device.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/tokens.dart';
import '../../kit/pack.dart';
import 'cup_card.dart';
import 'product_status.dart';

class _Notice {
  const _Notice(this.id, this.signature, this.title, this.body, [this.href]);
  final String id;

  /// A dismissed notice stays away until this changes.
  final String signature;
  final String title;
  final String body;
  final String? href;

  String get kind => id.split(':').first;
}

/// Every notice there is now, in order, before what she dismissed is taken out.
List<_Notice> _all(BuildContext context, AppSession session) {
  final AppSession(:data, :prefs, :profile, :today) = session;
  final lang = context.lang;
  final periods = session.periods.toList();
  final now = timeLocal();
  final due = visitNotice(data, profile.id, today);
  final lastBackup = prefs.lastBackupAt ?? profile.createdAt;
  final lastSaved = todayLocal(DateTime.parse(lastBackup).toLocal());
  final place = Device.instance.place;

  final shown = visibleFlags(flags(profile, data.periods, data.logs, today), profile.dismissed);
  return [
    // The most urgent first, and in their own order within a level.
    for (final level in const [FlagLevel.now, FlagLevel.soon, FlagLevel.mention])
      for (final f in shown)
        if (f.level == level) _Notice('flag:${f.id.name}', f.signature, context.t('flag.${f.level.name}'), context.t('flag.${f.id.name}')),
    for (final row in itemsFor(data, profile, today, today))
      if (row case DoseRow(taken: false, skipped: false) when row.time.compareTo(now) <= 0)
        _Notice(
          'med:${row.medicine.id}:${row.time}',
          today,
          context.t('notice.medicine'),
          context.t('notice.medicineBody', {'name': row.medicine.name, 'time': formatTime(row.time, lang)}),
          Routes.kit,
        ),
    for (final i in data.items)
      if (i.profileId == profile.id && isLow(i))
        _Notice('stock:${i.id}', '${i.stock}', context.t('notice.stock'), context.t('notice.stockBody', {'name': i.name, 'n': i.stock!}), Routes.kit),
    if (due != null)
      _Notice(
        'visit:next',
        '${due.date}${due.tests ? ':tests' : ''}',
        context.t('notice.visit'),
        [
          context.t('notice.visitBody', {'date': formatDate(due.date, lang)}),
          if (due.tests) context.t('notice.visitTests'),
        ].join(' ').trim(),
        Routes.visits,
      ),
    for (final p in data.plans)
      if (p.profileId == profile.id && p.end.compareTo(today) >= 0 && clash((start: p.start, end: p.end), periods, profile, today).result == ClashResult.likely)
        _Notice('clash:${p.id}', '${p.start} ${p.end}', p.title, '${formatRange(p.start, p.end, lang)}. ${context.t('clash.likely')}.'),
    if (periods.isNotEmpty && diffDays(today, lastSaved) > 60)
      _Notice('backup', today.substring(0, 7), context.t('notice.backup'), context.t('notice.backupBody'), Routes.settingsView('backup')),
    if (periods.isNotEmpty && place != InstallPlace.installed && place != InstallPlace.inApp)
      _Notice('install', '1', context.t('notice.install'), context.t('notice.installBody'), Routes.settingsView('install')),
  ];
}

class Notices extends StatelessWidget {
  const Notices({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final AppSession(:data, :profile) = session;
    final notices = _all(context, session).where((n) => profile.dismissed[n.id] != n.signature).take(2).toList();
    // A cup or tampon still in comes just below the doctor flags and cannot be dismissed.
    final using = profile.products?.using ?? const <ProductId>[];
    final tracked = using.isNotEmpty || data.ticks.any((x) => x.profileId == profile.id && x.product != null);
    final packs = data.items.any((i) => i.profileId == profile.id && i.when == Schedule.pack && !(i.archived ?? false));
    final card = notices.length < 2 && using.contains(ProductId.pad) && !using.contains(ProductId.cup);
    if (notices.isEmpty && !tracked && !card && !packs) return const SizedBox.shrink();
    final flagged = notices.where((n) => n.kind == 'flag').length;

    Widget render(_Notice n) => Panel(
      key: ValueKey('notice-${n.id}'),
      warn: true,
      children: [
        if (const {'flag', 'med', 'stock', 'visit'}.contains(n.kind)) Text(context.t('track.attention'), style: context.type.small.merge(context.type.strong)),
        Heading(n.title),
        Text(n.body),
        Links(
          children: [
            // A link keeps its own ink; the button takes the panel's.
            if (n.href case final href?) LcButton(context.t('notice.open'), href: href, onTap: () => context.open(href)),
            LcButton(
              context.t('action.dismiss'),
              kind: ButtonKind.plain,
              color: context.colors.warnInk,
              edged: true,
              onTap: () => context.save([
                Put(profile.copyWith(dismissed: {...profile.dismissed, n.id: n.signature})),
              ]),
            ),
          ],
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(top: Space.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // The stack's gap and the section's margin.
        spacing: Space.s2 + Space.s3,
        children: [
          for (final n in notices.take(flagged)) render(n),
          if (tracked) const ProductStatus(),
          if (packs) const PackNotices(),
          for (final n in notices.skip(flagged)) render(n),
          if (card) const CupCard(),
        ],
      ),
    );
  }
}
