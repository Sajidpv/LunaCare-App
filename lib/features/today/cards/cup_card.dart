/// Port of src/components/prod/CupCard.tsx: the only suggestion of a cup. Quiet, after a
/// period, and easy to put away for good.
library;

import 'package:material_ui/material_ui.dart';

import '../../../app/context_actions.dart';
import '../../../app/navigation.dart';
import '../../../app/routes.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../domain/ops.dart';
import '../../../domain/products.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';

class CupCard extends StatelessWidget {
  const CupCard({super.key});

  @override
  Widget build(BuildContext context) {
    final AppSession(:data, :prefs, :profile, :today) = context.session;
    if (prefs.discreet || !cupCard(data, profile, today)) return const SizedBox.shrink();
    void later() => context.save([Put(cupLater(profile, today))]);
    return TestId(
      'cup-card',
      child: Panel(
        children: [
          Heading(context.t('cup.card.title')),
          Text(context.t('cup.card.body')),
          Links(
            children: [
              LcButton(
                context.t('cup.card.open'),
                kind: ButtonKind.primary,
                href: Routes.cup,
                onTap: () {
                  // Opened first: saving takes this card away, and its context with it.
                  context.open(Routes.cup);
                  later();
                },
              ),
              LcButton(context.t('cup.card.later'), kind: ButtonKind.plain, onTap: later),
              LcButton(
                context.t('cup.card.never'),
                kind: ButtonKind.plain,
                onTap: () => context.save([
                  Put(profile.copyWith(dismissed: {...profile.dismissed, 'cupCard': 'never'})),
                ]),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
