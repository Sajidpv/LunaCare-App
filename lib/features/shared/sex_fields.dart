/// Port of src/components/contra/SexFields.tsx: the log sheet's sex notes and method effects.
/// Never shown in discreet mode.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/contra.dart';
import '../../domain/cycle/method.dart';
import '../../domain/gates.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import 'names.dart';
import 'pin_ask.dart';

class SexValue {
  const SexValue({this.intimacy, this.sex, this.ec});
  final Intimacy? intimacy;
  final SexNote? sex;
  final EcKind? ec;
}

class SexFields extends StatelessWidget {
  const SexFields({super.key, required this.value, required this.onChanged});
  final SexValue value;
  final ValueChanged<SexValue> onChanged;

  @override
  Widget build(BuildContext context) {
    final profile = context.session.profile;
    final by = value.sex?.by ?? const <SexBy>[];
    final broke = value.sex?.broke ?? false;
    void sex(List<SexBy>? nextBy, bool? nextBroke) => onChanged(
      SexValue(
        intimacy: value.intimacy,
        sex: (nextBy?.isNotEmpty ?? false) || (nextBroke ?? false) ? SexNote(by: nextBy, broke: nextBroke) : null,
        ec: value.ec,
      ),
    );
    return FormColumn(
      children: [
        Choice<Intimacy?>(
          label: context.t('log.intimacy'),
          value: value.intimacy,
          onChanged: (i) => onChanged(SexValue(intimacy: i, sex: value.sex, ec: value.ec)),
          options: [
            (null, context.t('sex.none')),
            (Intimacy.protected, context.t('intimacy.protected')),
            (Intimacy.unprotected, context.t('intimacy.unprotected')),
          ],
        ),
        Multi<SexBy>(
          label: context.t('contra.method'),
          value: by,
          onChanged: (next) => sex(next, value.sex?.broke),
          options: [
            (SexBy.condom, context.t('sex.condom')),
            if (profile.stage == Stage.cycling && currentUse(profile) != null) (SexBy.method, context.t('sex.method')),
          ],
        ),
        LcSwitch(label: context.t('sex.broke'), value: broke, onChanged: (v) => sex(value.sex?.by, v ? true : null)),
        Choice<EcKind>(
          label: context.t('ec.taken'),
          clearable: true,
          value: value.ec,
          onChanged: (ec) => onChanged(SexValue(intimacy: value.intimacy, sex: value.sex, ec: ec)),
          options: [(EcKind.pill, context.t('ec.pill')), (EcKind.iud, context.t('ec.iud'))],
        ),
      ],
    );
  }
}

/// Whether [SexOffer] has a button to show, so that a form can leave out its space.
bool sexOfferShown(Profile profile, ISODate today) => !profile.showIntimacy && adultGate(profile, today) != Gate.hidden;

/// Where an adult finds sex notes while they are off.
class SexOffer extends StatelessWidget {
  const SexOffer({super.key});

  Future<void> _add(BuildContext context) async {
    // The button goes away once the notes are on: the questions need a context that stays.
    final root = Navigator.of(context, rootNavigator: true).context;
    final AppSession(:profile, :today) = context.read<SessionCubit>().session!;
    final ask = adultGate(profile, today) == Gate.ask;
    if (ask) {
      final yes = await askLc(root, title: root.t('sex.add'), body: root.t('sex.adultAsk'), confirm: root.t('action.yes'));
      if (!yes || !root.mounted) return;
    }
    var next = profile.copyWith(showIntimacy: true);
    if (ask) {
      next = withContra(next, adult: true);
    }
    final pin = shouldAskPin(root, profile);
    await root.save([Put(pin ? markPinAsked(next) : next)]);
    if (pin && root.mounted) await showPinAsk(root);
  }

  @override
  Widget build(BuildContext context) {
    final AppSession(:profile, :today) = context.session;
    if (!sexOfferShown(profile, today)) return const SizedBox.shrink();
    return LcButton(context.t('sex.add'), wide: true, onTap: () => _add(context));
  }
}

class Effects extends StatelessWidget {
  const Effects({super.key, required this.value, required this.onChanged, required this.symptoms, required this.onSymptoms});
  final List<EffectId> value;
  final ValueChanged<List<EffectId>> onChanged;
  final List<SymptomId> symptoms;
  final ValueChanged<List<SymptomId>> onSymptoms;

  @override
  Widget build(BuildContext context) {
    final offer = offered(currentUse(context.session.profile)!.method);
    return FormColumn(
      children: [
        Multi<EffectId>(
          label: context.t('contra.effects'),
          value: value,
          onChanged: onChanged,
          options: [for (final e in offer.effects) (e, context.t('effect.${e.name}'))],
        ),
        if (offer.symptoms.isNotEmpty)
          Multi<SymptomId>(
            label: context.t('contra.effects'),
            value: symptoms,
            onChanged: onSymptoms,
            options: [for (final s in offer.symptoms) (s, symptomName(context, s.name))],
          ),
      ],
    );
  }
}
