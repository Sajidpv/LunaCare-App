/// This week's body signs as chips: the same record as the Body signs page, saved at once.
/// Port of src/components/BodySigns.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../../app/context_actions.dart';
import '../../../app/navigation.dart';
import '../../../app/routes.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../core/ids.dart';
import '../../../domain/bodysigns.dart';
import '../../../domain/models.dart';
import '../../../domain/ops.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';

/// Null when tracking is off, in pregnancy and in discreet mode.
List<SignId>? _signs(AppSession session) {
  final content = visibleContent(session.profile, session.today);
  return !session.prefs.discreet && (content.mode == BodyMode.adult || content.mode == BodyMode.teen) && content.signs.isNotEmpty ? content.signs : null;
}

class BodyCard extends StatelessWidget {
  const BodyCard({super.key});

  @override
  Widget build(BuildContext context) {
    if (_signs(context.session) == null) return const SizedBox.shrink();
    return TestId(
      'body-card',
      key: const Key('body-card'),
      child: Section(
        panel: true,
        children: [
          const BodyChips(),
          Links(
            children: [LcButton(context.t('track.signsAll'), kind: ButtonKind.plain, href: Routes.signs, onTap: () => context.open(Routes.signs))],
          ),
        ],
      ),
    );
  }
}

class BodyChips extends StatelessWidget {
  const BodyChips({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final signs = _signs(session);
    if (signs == null) return const SizedBox.shrink();
    final profile = session.profile;
    final weekStart = weekStartOf(session.today);
    final saved = session.data.checkins.where((c) => c.profileId == profile.id && c.weekStart == weekStart).firstOrNull;
    final on = [
      for (final s in signs)
        if ((saved?.signs[s] ?? 0) > 0) s,
    ];
    void change(List<SignId> chosen) {
      final next = {...?saved?.signs};
      for (final s in signs) {
        if (chosen.contains(s) && !on.contains(s)) {
          next[s] = 1;
        } else if (!chosen.contains(s) && on.contains(s)) {
          next.remove(s);
        }
      }
      final base = saved ?? CheckIn(id: newId(), profileId: profile.id, weekStart: weekStart);
      context.run([Put(base.copyWith(signs: next))], context.t('today.noted'));
    }

    return Multi<SignId>(
      label: context.t('track.signs'),
      value: on,
      onChanged: change,
      options: [
        for (final s in signs) (s, saved?.signs[s] == 2 ? '${context.t('track.${wireOf(s)}')}, ${context.t('track.lot')}' : context.t('track.${wireOf(s)}')),
      ],
    );
  }
}
