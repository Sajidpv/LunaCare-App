/// While cycling: a short list of care rows for what is on for this profile, under the notices.
/// Only words the app already uses elsewhere; three show until she asks.
/// Port of src/components/ForYou.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../../app/context_actions.dart';
import '../../../app/navigation.dart';
import '../../../app/routes.dart';
import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../core/ids.dart';
import '../../../domain/bodysigns.dart';
import '../../../domain/daily.dart';
import '../../../domain/models.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/local_state.dart';
import '../../../ui/tokens.dart';

class _Care {
  const _Care(this.id, this.title, {this.text, this.href, this.done});
  final String id;
  final String title;
  final String? text;
  final String? href;
  final VoidCallback? done;
}

List<_Care> _rows(BuildContext context, AppSession session) {
  final AppSession(:data, :profile, :prefs, :today) = session;
  final content = visibleContent(profile, today);
  final rows = itemsFor(data, profile, today, today);
  final care = <_Care>[];

  // Doses still to come; one that is already due is among the notices.
  final time = timeLocal();
  for (final row in rows) {
    if (row is! DoseRow || row.taken || row.skipped || row.time.compareTo(time) <= 0) continue;
    care.add(
      _Care(
        'dose ${row.medicine.id} ${row.time}',
        row.medicine.name,
        text: formatTime(row.time, context.lang),
        done: () => context.run(setDose(context.fresh, row.medicine, today, row.time, timeLocal(), newId), context.t('today.noted')),
      ),
    );
  }

  void tick(RoutineKind kind, String title, {String? text, String? href}) {
    final row = rows.whereType<ItemRow>().where((r) => r.item.kind == kind).firstOrNull;
    // Ticked already, or not in her list: only a row that leads somewhere stays.
    if (row == null || row.ticks.isNotEmpty) {
      if (href != null) care.add(_Care(kind.name, title, text: text, href: href));
      return;
    }
    care.add(
      _Care(
        kind.name,
        title,
        text: text,
        href: href,
        done: () => context.run(
          addTick(context.fresh, row.item, RoutineTick(id: newId(), profileId: profile.id, itemId: row.item.id, date: today, time: timeLocal())),
          context.t('today.noted'),
        ),
      ),
    );
  }

  if (!prefs.discreet) {
    final ideas = ['track.plate', 'track.h1', 'track.h2', 'track.h3'];
    if (content.mode == BodyMode.adult) {
      if (!profile.bodySigns!.hideFood) {
        care.add(_Care('food', context.t('track.food'), text: context.t(ideas[toDay(today) % ideas.length]), href: Routes.food));
      }
      tick(RoutineKind.exercise, context.t('track.move'), href: Routes.movement);
    } else if (content.mode == BodyMode.teen) {
      care.add(_Care('food', context.t('track.food'), text: context.t('track.teenFood')));
      tick(RoutineKind.exercise, context.t('track.move'), text: context.t('track.teenMove'));
    }
    final bleeding = session.periods.any((p) => p.start.compareTo(today) <= 0 && (p.end ?? p.bleedThrough ?? p.start).compareTo(today) >= 0);
    if (bleeding) tick(RoutineKind.water, context.t('track.water'));
    if ((profile.peri?.on ?? false) && profile.stage == Stage.cycling) care.add(_Care('asks', context.t('track.asks'), href: Routes.visits));
  }
  return care;
}

class ForYou extends StatefulWidget {
  const ForYou({super.key});

  @override
  State<ForYou> createState() => _ForYouState();
}

class _ForYouState extends LocalState<ForYou> {
  late final _all = local(false);

  @override
  Widget view(BuildContext context) {
    final care = _rows(context, context.session);
    if (care.isEmpty) return const SizedBox.shrink();
    return TestId(
      'for-you',
      key: const Key('for-you'),
      child: Section(
        panel: true,
        title: context.t('track.forYou'),
        children: [
          LcList(children: [for (final c in _all.value ? care : care.take(3)) _CareRow(c, key: ValueKey(c.id))]),
          if (care.length > 3)
            LcButton(context.t(_all.value ? 'action.showLess' : 'track.seeAll'), kind: ButtonKind.plain, onTap: () => _all.value = !_all.value),
        ],
      ),
    );
  }
}

/// `.row.wrapRow`: the words keep at least 160; the buttons go under them when they must.
class _CareRow extends StatelessWidget {
  const _CareRow(this.care, {super.key});
  final _Care care;

  @override
  Widget build(BuildContext context) {
    final buttons = [
      if (care.href case final href?)
        LcButton(
          context.t('track.open'),
          kind: ButtonKind.plain,
          href: href,
          label: '${context.t('track.open')}: ${care.title}',
          onTap: () => context.open(href),
        ),
      if (care.done case final done?) LcButton(context.t('track.done'), label: '${context.t('track.done')}: ${care.title}', onTap: done),
    ];
    final words = TitleSub(title: care.title, sub: care.text);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s1),
        child: LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(1);
            if (box.maxWidth >= 160 + buttons.length * (80 * scale + Space.s3)) {
              return Row(
                spacing: Space.s3,
                children: [
                  Expanded(child: words),
                  ...buttons,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                words,
                Links(children: buttons),
              ],
            );
          },
        ),
      ),
    );
  }
}
