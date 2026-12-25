/// Today's pregnancy chance, and the words that must go with any daily level.
/// Port of src/components/Chance.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../app/navigation.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/cycle/chance.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import 'calendar_view_model.dart';
import 'month_grid.dart';

export 'calendar_view_model.dart' show chanceFor, levelKey;

/// Why there is no level.
class NoLevel extends StatelessWidget {
  const NoLevel({super.key, required this.reason});
  final NoChance reason;

  @override
  Widget build(BuildContext context) => Muted(context.t('chance.no.${reason.name}'), small: true);
}

/// To go among the other children of a column or card, which sets the space between them.
List<Widget> chanceNotes(BuildContext context, ChanceShown value) => [
  if (value.rough) Text(context.t('chance.rough', {'n': value.m}), style: context.type.small),
  if (value.rough && context.session.profile.typicalCycle == null)
    Links(
      children: [
        LcButton(
          context.t('chance.enter'),
          kind: ButtonKind.plain,
          textStyle: context.type.small.copyWith(decoration: TextDecoration.underline),
          href: Routes.settingsView('cycle'),
          onTap: () => context.open(Routes.settingsView('cycle')),
        ),
      ],
    ),
  TestId('chance-caution', child: Muted(context.t('chance.caution'), small: true)),
];

/// Today's card. Nothing at all in discreet mode.
class TodayChance extends StatelessWidget {
  const TodayChance({super.key, this.inset = false});

  /// A part of the main card on Today, not a card of its own.
  final bool inset;

  Widget _card(BuildContext context, List<Widget> children) => TestId(
    'chance',
    child: inset
        ? Container(
            padding: const EdgeInsets.only(top: Space.s3),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.colors.line)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Space.s1, children: children),
          )
        : Padding(
            padding: const EdgeInsets.only(top: Space.s8),
            child: Panel(gap: Space.s3, padding: const EdgeInsets.fromLTRB(Space.s4, Space.s4, Space.s4, Space.s4 + Space.s1), children: children),
          ),
  );

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final value = chanceFor(session);
    switch (value) {
      case null:
        return const SizedBox.shrink();
      // The method's own card says what stands in place of the level.
      case ChanceHidden(:final reason):
        if (reason == NoChance.method && (session.profile.contra?.show ?? false)) return const SizedBox.shrink();
        return _card(context, [NoLevel(reason: reason)]);
      case ChanceShown():
        final level = value.on(session.today)!;
        return _card(context, [
          if (value.cycleOnly) Text(context.t('contra.cycleTitle'), style: context.type.small),
          Text.rich(
            TextSpan(
              children: [
                WidgetSpan(alignment: PlaceholderAlignment.middle, child: LevelMark(level)),
                TextSpan(text: ' ${context.t('chance.today', {'level': context.t(levelKey(value, level))})}'),
              ],
            ),
            style: context.type.strong,
          ),
          Text(context.t('chance.date', {'date': formatDate(value.ovulation, context.lang)})),
          ...chanceNotes(context, value),
        ]);
    }
  }
}
