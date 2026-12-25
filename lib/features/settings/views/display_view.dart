/// Settings, "Language and display": choices that take effect at once and are undone with
/// one tap.
library;

import 'package:flutter/widgets.dart';

import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../domain/models.dart';
import '../../../ui/controls.dart';
import '../../../ui/sheet.dart';

class DisplayView extends StatelessWidget {
  const DisplayView({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = context.session.prefs;
    void set(Prefs Function(Prefs p) change) => context.store.setPrefs(change);
    return FormColumn(
      children: [
        Choice<Lang>(
          label: context.t('set.language'),
          value: prefs.lang,
          options: const [(Lang.en, 'English'), (Lang.ml, 'മലയാളം')],
          onChanged: (v) => set((p) => p.copyWith(lang: v)),
        ),
        Choice<ThemePref>(
          label: context.t('set.theme'),
          value: prefs.theme,
          options: [
            (ThemePref.system, context.t('set.themeSystem')),
            (ThemePref.light, context.t('set.themeLight')),
            (ThemePref.dark, context.t('set.themeDark')),
          ],
          onChanged: (v) => set((p) => p.copyWith(theme: v)),
        ),
        LcSwitch(
          label: context.t('set.discreet'),
          hint: context.t('set.discreetHint'),
          value: prefs.discreet,
          onChanged: (on) => set((p) => p.copyWith(discreet: on)),
        ),
        LcSwitch(
          label: context.t('set.checkInAuto'),
          hint: context.t('set.checkInAutoHint'),
          value: prefs.checkInAuto != false,
          onChanged: (on) => set((p) => p.copyWith(checkInAuto: () => on)),
        ),
        Choice<TempUnit>(
          label: context.t('set.temp'),
          hint: context.t('set.weightUnit'),
          value: prefs.tempUnit,
          options: const [(TempUnit.c, '°C'), (TempUnit.f, '°F')],
          onChanged: (v) => set((p) => p.copyWith(tempUnit: v)),
        ),
        Choice<int>(
          label: context.t('set.weekStart'),
          value: prefs.weekStart,
          options: [(0, context.t('set.sunday')), (1, context.t('set.monday'))],
          onChanged: (v) => set((p) => p.copyWith(weekStart: v)),
        ),
      ],
    );
  }
}
