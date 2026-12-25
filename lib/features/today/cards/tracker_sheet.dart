/// Add or remove what Today tracks. Gated as in Settings; turning off keeps what was saved.
/// Port of src/components/TrackerSheet.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../../app/context_actions.dart';
import '../../../app/navigation.dart';
import '../../../app/routes.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../domain/age.dart';
import '../../../domain/contra.dart';
import '../../../domain/gates.dart';
import '../../../domain/models.dart';
import '../../../domain/ops.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/sheet.dart';
import '../../kit/what_i_use.dart';
import '../../settings/views/mode_settings.dart';
import '../../shared/opt_in_sheet.dart';
import '../../shared/sex_fields.dart';

Future<void> showTrackerSheet(BuildContext context) => showLcSheet<void>(context, title: context.t('track.title'), body: (_) => const _TrackerBody());

class _TrackerBody extends StatelessWidget {
  const _TrackerBody();

  /// The sheet closes first: the page under it is about to change.
  void _go(BuildContext context, String location) {
    final root = Navigator.of(context, rootNavigator: true).context;
    Navigator.pop(context);
    root.open(location);
  }

  Widget _link(BuildContext context, String key, String location) => Links(
    children: [LcButton(context.t(key), href: location, onTap: () => _go(context, location))],
  );

  Widget _part(List<Widget> children) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final profile = session.profile;
    final today = session.today;
    final discreet = session.prefs.discreet;
    void save(Profile next) => context.save([Put(next)]);
    final pregnant = profile.stage == Stage.pregnant;
    final young = profile.stage == Stage.firstPeriods || isMinor(profile, today);
    final private = !discreet && !young;
    final hasMethod = profile.contra?.uses.isNotEmpty ?? false;

    return FormColumn(
      children: [
        Muted(context.t('track.kept')),
        if (!pregnant && !discreet)
          LcSwitch(
            label: context.t('signs.title'),
            hint: context.t('track.bodyHelp'),
            value: profile.bodySigns?.enabled ?? false,
            onChanged: (on) {
              if (on) {
                showOptInSheet(context);
              } else {
                save(profile.copyWith(bodySigns: () => profile.bodySigns?.copyWith(enabled: false)));
              }
            },
          ),
        if (private && profile.stage == Stage.cycling && adultGate(profile, today) != Gate.hidden)
          _part([
            Text(context.t('track.methodHelp')),
            if (hasMethod)
              LcSwitch(
                label: context.t('track.methodShow'),
                value: profile.contra!.show,
                onChanged: (show) => save(withContra(profile, show: show)),
              ),
            _link(context, 'track.methodSet', Routes.method),
          ]),
        const WhatIUse(),
        _part([Text(context.t('track.medicines')), _link(context, 'track.medicinesSet', Routes.kit)]),
        LcSwitch(
          label: context.t('track.list'),
          hint: context.t('track.listHelp'),
          value: !(profile.daily?.hidden ?? false),
          onChanged: (on) => save(
            profile.copyWith(
              daily: () => DailyPrefs(hidden: !on, presetOffered: profile.daily?.presetOffered ?? false),
            ),
          ),
        ),
        if (private && profile.stage == Stage.cycling)
          if (profile.showIntimacy)
            LcSwitch(
              label: context.t('track.sexOn'),
              hint: context.t('track.sexHelp'),
              value: true,
              onChanged: (_) => save(profile.copyWith(showIntimacy: false)),
            )
          else
            _part([Text(context.t('track.sexHelp')), const SexOffer()]),
        if (!discreet && ModeSettings.shows(profile, today)) const ModeSettings(),
        if (private) _part([Text(context.t('track.preg')), _link(context, 'track.pregSet', Routes.settingsView('profile'))]),
        LcButton(context.t('action.done'), kind: ButtonKind.primary, onTap: () => Navigator.pop(context)),
      ],
    );
  }
}
