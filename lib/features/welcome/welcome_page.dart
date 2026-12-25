/// Port of src/app/welcome/page.tsx: language, privacy (or restore a backup), who she is, the
/// last period, the optional questions and the PIN. Outside the app's frame. The mandatory
/// answers have no way past them, and there is no Skip.
library;

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/page.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../data/store.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/paths.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../lock/code_step.dart';
import '../settings/views/backup.dart';
import '../settings/views/pin_settings.dart' show cryptoAvailable;
import '../shared/profile_fields.dart';
import 'welcome_extras.dart';
import 'welcome_view_model.dart';

/// iOS in a browser, not yet added to the Home Screen. (The phone apps count as installed.)
bool _needsInstall(BuildContext context) => Device.instance.place != InstallPlace.installed && Theme.of(context).platform == TargetPlatform.iOS;

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) {
      final session = context.read<SessionCubit>();
      return WelcomeCubit(context.read<LunaStore>(), today: () => session.state.today);
    },
    child: Material(
      color: context.colors.bg,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle(context.colors),
        child: SafeArea(
          child: BlocBuilder<WelcomeCubit, WelcomeState>(
            builder: (context, s) => SingleChildScrollView(
              // A new step starts at its top.
              key: ValueKey(s.step),
              padding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, Space.s12),
              child: Center(
                child: ConstrainedBox(
                  // As every page's `<main>`: wider from 900 px.
                  constraints: BoxConstraints(maxWidth: (context.isWide ? Space.wideContent : Space.content) - 2 * Space.gutter),
                  child: s.step == 1 ? _language(context) : _step(context, s),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _language(BuildContext context) {
    final discreet = context.read<SessionCubit>().state.prefs.discreet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s6),
        if (!discreet) const Align(alignment: AlignmentDirectional.centerStart, child: Blossom(size: 72)),
        const SizedBox(height: Space.s4),
        // In both languages: neither is chosen yet.
        Heading('Choose your language\nഭാഷ തിരഞ്ഞെടുക്കുക', style: context.type.statement, level: 1),
        const SizedBox(height: Space.s2),
        FormColumn(
          gap: Space.s2,
          children: [
            for (final (lang, label) in const [(Lang.en, 'English'), (Lang.ml, 'മലയാളം')])
              LcButton(label, wide: true, onTap: () => context.read<WelcomeCubit>().chooseLanguage(lang)),
          ],
        ),
      ],
    );
  }

  Widget _step(BuildContext context, WelcomeState s) {
    final cubit = context.read<WelcomeCubit>();
    String optional(String key) => context.t('ob.optional', {'label': context.t(key)});

    Widget heading(String text) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.s6),
        Muted(context.t('welcome.step', {'step': s.step, 'total': welcomeSteps}), small: true),
        const SizedBox(height: Space.s6),
        Heading(text, style: context.type.title, level: 1),
        const SizedBox(height: Space.s2),
      ],
    );

    Widget nav(VoidCallback action, [String label = 'ob.continue']) => Padding(
      padding: const EdgeInsets.only(top: Space.s8),
      child: FormColumn(
        gap: 20,
        children: [
          if (s.missing) FormError(context.t('ob.required')),
          LcButton(context.t(label), kind: ButtonKind.primary, wide: true, onTap: s.busy ? null : action),
          LcButton(context.t('action.back'), kind: ButtonKind.plain, wide: true, onTap: cubit.back),
        ],
      ),
    );

    final children = switch (s.step) {
      2 => [
        heading(context.t('privacy.onDevice')),
        if (_needsInstall(context)) Panel(warn: true, children: [Text(context.t('privacy.iosInstall'))]),
        Points([context.t('privacy.noServer')]),
        Points([context.t('privacy.open')], icon: LcIcons.lock),
        nav(cubit.next),
        if (s.restoring) const RestoreBackup() else LcButton(context.t('welcome.restore'), kind: ButtonKind.plain, wide: true, onTap: cubit.restore),
      ],
      3 => [
        heading(context.t('welcome.about')),
        LcField(key: const Key('welcome-name'), label: context.t('welcome.name'), value: s.name, maxLength: Limits.name, onChanged: cubit.typeName),
        Pair(
          LcSelect<int?>(label: context.t('family.birthMonth'), value: s.month, options: monthOptions(context.lang, '–'), onChanged: cubit.setMonth),
          LcSelect<int?>(label: context.t('family.birthYear'), value: s.year, options: _years(cubit.today), onChanged: cubit.setYear),
        ),
        Choice<Stage>(
          label: context.t('welcome.stage'),
          value: s.stage,
          options: [for (final stage in Stage.values) (stage, context.t('stage.${wireOf(stage)}'))],
          onChanged: (v) => cubit.setStage(v!),
        ),
        nav(cubit.next),
      ],
      4 => [
        heading(context.t(s.stage == Stage.pregnant ? 'stage.pregnant' : 'welcome.last')),
        WhenFields(stage: s.stage, value: s.when, today: cubit.today, error: s.error == null ? null : context.t(s.error!), onChanged: cubit.setWhen),
        if (s.stage != Stage.pregnant) ...[
          if (s.when.start.isNotEmpty)
            DateField(label: optional('welcome.lastEnd'), value: s.end, min: s.when.start, max: cubit.today, onChanged: cubit.setEnd),
          LcStepper(label: optional('welcome.cycle'), value: s.cycle, onChanged: cubit.setCycle, min: 15, max: 90),
          LcStepper(label: optional('ob.length'), value: s.length, onChanged: cubit.setLength, min: 1, max: 14),
        ],
        nav(cubit.next),
      ],
      5 => [
        heading(context.t('ob.more')),
        WelcomeExtras(stage: s.stage, adult: cubit.adult, today: cubit.today, value: s.extra, onChanged: cubit.setExtra),
        nav(cubit.next),
      ],
      _ => [
        heading(optional('ob.pin')),
        if (s.code.isNotEmpty)
          CodeStep(code: s.code, busy: s.busy, onDone: () => cubit.finish(s.code), onCancel: cubit.hideCode)
        else ...[
          Panel(warn: true, children: [Text(context.t('pin.forgetWarning'))]),
          if (cryptoAvailable()) ...[
            LcField.pin(key: const Key('welcome-pin'), label: optional('lock.newPin'), value: s.pin, onChanged: cubit.typePin),
            LcField.pin(
              key: const Key('welcome-again'),
              label: optional('lock.repeatPin'),
              value: s.again,
              error: s.error == null ? null : context.t(s.error!),
              onChanged: cubit.typeAgain,
            ),
          ] else
            Text(context.t('set.pinUnavailable')),
          nav(cubit.start, 'welcome.finish'),
        ],
      ],
    };
    return FormColumn(gap: Space.s2, children: children);
  }

  static List<(int?, String)> _years(ISODate today) {
    final year = int.parse(today.substring(0, 4));
    return yearOptions(year - 100, year, '–');
  }
}
