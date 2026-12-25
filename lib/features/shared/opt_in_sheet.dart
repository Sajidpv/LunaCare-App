/// Turning body signs on. It is never prompted by logged data.
/// Port of src/components/OptIn.tsx.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/age.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/sheet.dart';

/// Turns body signs on. True when she did.
Future<bool> showOptInSheet(BuildContext context) async =>
    await showLcSheet<bool>(
      context,
      title: context.t('signs.condition'),
      body: (_) => BlocProvider(create: (context) => OptInViewModel(context.read<SessionCubit>().session!), child: const _OptInForm()),
    ) ??
    false;

class OptInState extends Equatable {
  const OptInState({this.told, this.adult, required this.track, required this.weight, required this.waist, required this.young});
  final Told? told;
  final bool? adult;
  final List<SignId> track;
  final bool weight;
  final bool waist;

  /// Under 18, or in first periods: no age question, acne and hair growth only.
  final bool young;

  OptInState copyWith({Told? Function()? told, bool? adult, List<SignId>? track, bool? weight, bool? waist}) => OptInState(
    told: told == null ? this.told : told(),
    adult: adult ?? this.adult,
    track: track ?? this.track,
    weight: weight ?? this.weight,
    waist: waist ?? this.waist,
    young: young,
  );

  @override
  List<Object?> get props => [told, adult, track, weight, waist, young];
}

class OptInViewModel extends Cubit<OptInState> {
  OptInViewModel(AppSession session)
    : profile = session.profile,
      super(
        OptInState(
          told: session.profile.bodySigns?.told,
          adult: session.profile.bodySigns?.adult,
          track: session.profile.bodySigns?.track ?? SignId.values,
          weight: session.profile.bodySigns?.showWeight ?? false,
          waist: session.profile.bodySigns?.showWaist ?? false,
          young: session.profile.stage == Stage.firstPeriods || isMinor(session.profile, session.today),
        ),
      );

  final Profile profile;

  void change(OptInState next) => emit(next);

  /// [now] is the profile as it is at this moment.
  Profile turnedOn(Profile now) {
    final old = now.bodySigns;
    final full = state.adult == true && !state.young;
    return now.copyWith(
      bodySigns: () => BodySigns(
        enabled: true,
        track: full ? state.track : const [SignId.acne, SignId.hairGrowth],
        showWeight: full && state.weight,
        showWaist: full && state.waist,
        hideFood: old?.hideFood ?? false,
        level: old?.level ?? PlanLevel.beginner,
        adult: state.adult,
        told: state.told,
      ),
    );
  }
}

class _OptInForm extends StatelessWidget {
  const _OptInForm();

  @override
  Widget build(BuildContext context) {
    final vm = context.read<OptInViewModel>();
    final s = context.watch<OptInViewModel>().state;
    void turnOn() {
      final now = context.fresh.profiles.where((p) => p.id == vm.profile.id).firstOrNull ?? vm.profile;
      context.run([Put(vm.turnedOn(now))], context.t('today.noted'));
      Navigator.pop(context, true);
    }

    final yesNo = [(true, context.t('action.yes')), (false, context.t('action.no'))];
    return FormColumn(
      children: [
        Text(context.t('signs.keeps')),
        Choice<Told>(
          label: context.t('signs.told'),
          clearable: true,
          value: s.told,
          onChanged: (v) => vm.change(s.copyWith(told: () => v)),
          options: [(Told.yes, context.t('action.yes')), (Told.no, context.t('action.no')), (Told.skip, context.t('signs.toldSkip'))],
        ),
        if (!s.young)
          Choice<bool>(
            label: context.t('signs.age'),
            value: s.adult,
            onChanged: (v) => vm.change(s.copyWith(adult: v)),
            options: yesNo,
          ),
        if (s.adult == true && !s.young) ...[
          Multi<SignId>(
            label: context.t('signs.choose'),
            value: s.track,
            onChanged: (v) => vm.change(s.copyWith(track: v)),
            options: [for (final sign in SignId.values) (sign, context.t('signs.${wireOf(sign)}'))],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Muted(context.t('signs.optional')),
              LcSwitch(
                label: context.t('signs.trackWeight'),
                value: s.weight,
                onChanged: (v) => vm.change(s.copyWith(weight: v)),
              ),
              LcSwitch(
                label: context.t('signs.trackWaist'),
                value: s.waist,
                onChanged: (v) => vm.change(s.copyWith(waist: v)),
              ),
            ],
          ),
        ],
        LcButton(context.t('signs.turnOn'), kind: ButtonKind.primary, onTap: turnOn),
      ],
    );
  }
}
