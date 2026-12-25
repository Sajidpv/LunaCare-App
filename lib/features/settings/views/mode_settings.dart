/// Perimenopause and body notes: port of src/components/mode/Settings.tsx. Off until she
/// turns them on; nothing suggests them.
library;

import 'package:flutter/widgets.dart';

import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../domain/gates.dart';
import '../../../domain/models.dart';
import '../../../domain/ops.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/sheet.dart';

class ModeSettings extends StatelessWidget {
  const ModeSettings({super.key});

  /// False when there would be nothing to draw.
  static bool shows(Profile profile, ISODate today) => periGate(profile, today) != Gate.hidden || bodyGate(profile, today);

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final profile = session.profile;
    final today = session.today;
    final peri = periGate(profile, today);
    final notes = profile.bodyNotes ?? const BodyNotes(mucus: false, basal: false);
    void save(Profile next) => context.save([Put(next)]);
    return FormColumn(
      children: [
        if (peri != Gate.hidden)
          TestId(
            'peri-settings',
            key: const Key('peri-settings'),
            child: Panel(
              children: [
                Heading(context.t('peri.title')),
                Text(context.t('peri.opening')),
                Muted(context.t('peri.age')),
                if (peri == Gate.ask)
                  Choice<bool>(
                    label: context.t('prod.adult'),
                    value: null,
                    options: [(true, context.t('action.yes')), (false, context.t('action.no'))],
                    onChanged: (adult) {
                      if (adult == null) return;
                      final products = profile.products;
                      save(
                        profile.copyWith(
                          products: () => products?.copyWith(adult: () => adult) ?? Products(using: const [], adult: adult),
                        ),
                      );
                    },
                  )
                else
                  LcSwitch(
                    label: context.t('peri.title'),
                    value: profile.peri?.on ?? false,
                    onChanged: (on) => save(
                      profile.copyWith(
                        peri: () => profile.peri?.copyWith(on: on) ?? Peri(on: on, since: today),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (bodyGate(profile, today))
          Panel(
            children: [
              Text(context.t('body.caution'), style: const TextStyle(fontWeight: FontWeight.w700)),
              LcSwitch(
                label: context.t('body.mucusSwitch'),
                value: notes.mucus,
                onChanged: (on) => save(profile.copyWith(bodyNotes: () => notes.copyWith(mucus: on))),
              ),
              LcSwitch(
                label: context.t('body.basalSwitch'),
                value: notes.basal,
                onChanged: (on) => save(profile.copyWith(bodyNotes: () => notes.copyWith(basal: on))),
              ),
            ],
          ),
      ],
    );
  }
}
