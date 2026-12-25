/// Port of src/components/contra/Today.tsx.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/context_actions.dart';
import '../../../app/navigation.dart';
import '../../../app/routes.dart';
import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/models.dart';
import '../../../ui/controls.dart';
import '../../../ui/icons.g.dart';
import '../../../ui/layout.dart';
import '../../../ui/paths.dart';
import '../../../ui/tokens.dart';
import '../../method/method_today_view_model.dart';
import '../../method/worried_sheet.dart';
import 'health_part.dart';

class MethodToday extends StatelessWidget {
  const MethodToday({super.key, required this.part});
  final HealthPart part;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => MethodTodayViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<MethodTodayViewModel, MethodTodayState>(
      builder: (context, state) {
        final cards = part == HealthPart.urgent ? _urgent(context, state) : _rest(context, state);
        if (cards.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: Space.s8),
          // The stack's gap of 8 and the section's margin of 12 add up.
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: Space.s2 + Space.s3, children: cards),
        );
      },
    ),
  );

  /// Dismisses [id] until [signature] changes.
  void _dismiss(BuildContext context, String id, String signature) => context.save(context.read<MethodTodayViewModel>().dismiss(id, signature));

  List<Widget> _urgent(BuildContext context, MethodTodayState state) => [
    if (state.testFrom case final from?)
      Panel(
        warn: true,
        children: [
          Text(context.t('ec.test', {'date': formatDate(from, context.lang)})),
          Text(context.t('ec.testMore'), style: context.type.small),
          Links(
            children: [LcButton(context.t('action.dismiss'), color: context.colors.warnInk, onTap: () => _dismiss(context, 'test', from))],
          ),
        ],
      ),
    if (state.couldAsk)
      Panel(
        warn: true,
        children: [
          Text(context.t('contra.couldPregnant')),
          Links(
            children: [
              LcButton(
                context.t('action.yes'),
                color: context.colors.warnInk,
                onTap: () => _dismiss(context, 'couldPregnant', context.read<SessionCubit>().session!.today),
              ),
              LcButton(context.t('action.no'), color: context.colors.warnInk, onTap: () => _dismiss(context, 'couldPregnant', '-')),
            ],
          ),
        ],
      ),
  ];

  List<Widget> _rest(BuildContext context, MethodTodayState state) {
    final discreet = context.strings.discreet;
    final line = state.line;
    return [
      if (line != null) TestId('method-line', child: _Line(line)),
      for (final d in state.due)
        TestId(
          'due',
          child: Panel(
            warn: true,
            children: [
              Text(
                discreet
                    ? context.t('contra.due')
                    : context.t('contra.due', {'what': context.t('contra.what.${d.what.name}'), 'date': formatDate(d.date, context.lang)}),
              ),
              Links(
                children: [
                  LcButton(context.t('action.dismiss'), color: context.colors.warnInk, onTap: () => _dismiss(context, 'due:${d.what.name}', d.signature)),
                ],
              ),
            ],
          ),
        ),
      if (state.stringCheck) Panel(warn: true, children: [Text(context.t('contra.checkStrings'))]),
      if (state.worry case final event?)
        TestId(
          'worried',
          child: _WorryRow([
            LcButton(context.t('ec.row'), onTap: () => showWorriedSheet(context)),
            LcButton(context.t('ec.notNow'), kind: ButtonKind.plain, onTap: () => _dismiss(context, 'ec', event)),
            if (state.spotting) Text(context.t('ec.spotting')),
          ]),
        ),
      if (state.askMethod)
        _WorryRow([
          LcButton(
            context.t('contra.which'),
            kind: ButtonKind.plain,
            href: Routes.method,
            textStyle: const TextStyle(decoration: TextDecoration.underline),
            onTap: () => context.open(Routes.method),
          ),
          LcButton(context.t('action.dismiss'), kind: ButtonKind.plain, onTap: () => _dismiss(context, 'askMethod', '1')),
        ]),
    ];
  }
}

/// `.panel.worryRow`: side by side, wrapping.
class _WorryRow extends StatelessWidget {
  const _WorryRow(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Space.s2,
        runSpacing: Space.s2,
        children: [
          // The panel's margin of 8 stays on all but the first.
          for (final (i, child) in children.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : Space.s2),
              child: child,
            ),
        ],
      ),
    ],
  );
}

/// The method she uses; opens its page.
class _Line extends StatelessWidget {
  const _Line(this.card);
  final MethodLineCard card;

  @override
  Widget build(BuildContext context) {
    final sub = context.type.sub.copyWith(color: context.colors.muted);
    final line = card.line;
    return Pressable(
      onTap: () => context.open(Routes.method),
      href: Routes.method,
      radius: Radii.panel,
      shrink: false,
      child: Panel(
        children: [
          Row(
            spacing: Space.s2,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('contra.m.${card.method.name}'), style: context.type.strong),
                    if (card.missed) ...[
                      Text(context.t(card.method == MethodId.chhaya ? 'contra.chhayaMissed' : 'contra.missed'), style: sub),
                      if (card.method != MethodId.chhaya) Text(context.t('pack.missed'), style: sub),
                    ] else if (line != null)
                      Text(context.t(line.key, {'n': line.n ?? 0}), style: sub),
                    for (final date in card.shots) Text(context.t('contra.shotDue', {'date': formatDate(date, context.lang)}), style: sub),
                    Text(context.t('contra.never100'), style: sub),
                  ],
                ),
              ),
              const LcIcon(LcIcons.chevronRight, size: 18),
            ],
          ),
        ],
      ),
    );
  }
}
