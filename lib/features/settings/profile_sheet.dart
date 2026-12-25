/// The profile switcher and "Add a profile". Port of src/components/ProfileSheet.tsx. This is the
/// inside of the sheet; its title and X are already around it (lib/app/sheets.dart).
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/cycle/periods.dart';
import '../../domain/family.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/profile.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/paths.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../shared/profile_fields.dart';
import '../shared/safety.dart';
import 'family_overview.dart';

const _stages = [Stage.cycling, Stage.firstPeriods, Stage.pregnant];
const Who _nobody = (relation: null, birthYear: null, birthMonth: null, birthDay: null);

class ProfileSheetBody extends StatefulWidget {
  const ProfileSheetBody({super.key});

  @override
  State<ProfileSheetBody> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends LocalState<ProfileSheetBody> {
  late final _who = local<Who>(_nobody);
  late final _adding = local(false);
  late final _name = local('');
  late final _stage = local(Stage.cycling);
  late final _when = local<When>(noWhen);
  late final _error = local<String?>(null);
  bool _done = false;

  void _select(String id) {
    unawaited(context.store.setPrefs((p) => p.copyWith(activeProfileId: () => id)));
    Navigator.pop(context);
  }

  void _add() {
    // The sheet stays on screen while it leaves: a second tap must not add a second profile.
    if (_done) return;
    final today = context.read<SessionCubit>().session!.today;
    final stage = _stage.value, when = _when.value;
    var next = withWho(newProfile(_name.value.trim(), stage), _who.value);
    Period? first;
    if (stage == Stage.pregnant) {
      if (!when.unknown) {
        next = next.copyWith(
          pregnancy: () => PregnancyInfo(basis: when.basis, date: when.pregDate, startedOn: today),
        );
      }
    } else if (when.start.isNotEmpty) {
      final plan = planSave(
        const [],
        Period(id: newId(), profileId: next.id, start: when.start),
        today: today,
        periodLength: 5,
      );
      if (plan case SaveRefused(:final reason)) {
        _error.value = context.t('period.${reason.name}');
        return;
      }
      if (plan case PeriodSave(:final period)) {
        first = period;
      }
    }
    _done = true;
    unawaited(context.save([Put(next), if (first != null) Put(first)]));
    _select(next.id);
  }

  @override
  Widget view(BuildContext context) {
    final AppSession(:data, :profile, :prefs, :today) = context.session;
    final many = data.profiles.length > 1;
    final overview = !prefs.discreet && many;
    final pinSees = Muted(context.t('family.pinSees'), small: true);
    return FormColumn(
      children: [
        LcList(
          children: [
            for (final p in data.profiles)
              Pressable(
                key: ValueKey(p.id),
                onTap: () => _select(p.id),
                selected: p.id == profile.id,
                shrink: false,
                radius: Radii.cell,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Space.tap),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.s3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Space.s3,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TitleSub(title: p.name, sub: p.relation == null ? null : context.t('family.rel.${p.relation!.name}')),
                              if (overview) OverviewLine(profile: p),
                            ],
                          ),
                        ),
                        if (p.id == profile.id) Semantics(label: context.t('profile.selected'), child: const LcIcon(LcIcons.check, size: 22)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (overview) Safety(text: context.t('estimate.safety')),
        if (many) pinSees,
        if (data.profiles.length >= maxProfiles)
          Muted(context.t('profile.limit', {'n': maxProfiles}))
        else if (_adding.value)
          ..._form(context, today, pinSees: !many)
        else
          LcButton(context.t('profile.add'), onTap: () => _adding.value = true),
      ],
    );
  }

  List<Widget> _form(BuildContext context, String today, {required bool pinSees}) {
    final who = _who.value;
    final stage = _stage.value;
    final ready = _name.value.trim().isNotEmpty && who.birthMonth != null && who.birthYear != null && whenAnswered(stage, _when.value, today);
    return [
      LcField(label: context.t('welcome.name'), value: _name.value, maxLength: Limits.name, onChanged: (v) => _name.value = v),
      FamilyFields(value: who, today: today, onChanged: (v) => _who.value = v),
      Choice(
        label: context.t('welcome.stage'),
        options: [for (final s in _stages) (s, context.t('stage.${s.name}'))],
        value: stage,
        onChanged: (v) {
          if (v == null) return;
          _stage.value = v;
          _when.value = noWhen;
        },
      ),
      WhenFields(
        stage: stage,
        value: _when.value,
        today: today,
        error: _error.value,
        onChanged: (v) {
          _error.value = null;
          _when.value = v;
        },
      ),
      if (isOtherAdult(withWho(newProfile('', stage), who), today)) Panel(warn: true, children: [Text(context.t('family.consent'))]),
      if (pinSees) Muted(context.t('family.pinSees'), small: true),
      LcButton(context.t('action.add'), kind: ButtonKind.primary, onTap: ready ? _add : null),
    ];
  }
}
