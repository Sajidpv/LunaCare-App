/// Settings, "Profile".
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../app/sheets.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/family.dart';
import '../../../domain/limits.dart';
import '../../../domain/models.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/sheet.dart';
import '../../shared/profile_fields.dart';
import '../../weeks/stop_sheets.dart';
import '../editable.dart';
import '../settings_view_model.dart';

/// The order of ProfileSheet.tsx.
const _stages = [Stage.cycling, Stage.firstPeriods, Stage.pregnant];

class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => ProfileViewModel(context.read<SessionCubit>(), context.actions.drafts),
    child: Editable<ProfileViewModel, ProfileDraft>(read: _read, edit: _edit),
  );

  Widget _read(BuildContext context, EditState<ProfileDraft> s, Widget editButton) {
    final p = s.profile;
    final many = context.session.data.profiles.length > 1;
    String two(int n) => n.toString().padLeft(2, '0');
    final birth = switch ((p.birthYear, p.birthMonth)) {
      (null, _) => context.t('set.notSet'),
      (final y?, null) => '$y',
      (final y?, final m?) => formatDate(
        '$y-${two(m)}-${two(p.birthDay ?? 1)}',
        context.lang,
        p.birthDay != null ? DateStyle.dayMonthYear : DateStyle.monthYear,
      ),
    };
    final pregnancy = p.pregnancy;
    return FormColumn(
      children: [
        Values([
          (context.t('set.name'), p.name),
          (context.t('family.relation'), p.relation == null ? context.t('set.notSet') : context.t('family.rel.${p.relation!.name}')),
          (context.t('set.birth'), birth),
          (context.t('set.stage'), context.t('stage.${p.stage.name}')),
          if (p.stage == Stage.pregnant && pregnancy != null)
            (context.t(pregnancy.basis == PregnancyBasis.lmp ? 'preg.lmp' : 'preg.dueDate'), formatDate(pregnancy.date, context.lang, DateStyle.dayMonthYear)),
        ]),
        if (isOtherAdult(p, s.today)) Muted(context.t('family.consent')),
        editButton,
        LcButton(context.t('profile.switch'), onTap: () => showProfileSheet(context)),
        if (many) LcButton(context.t('set.deleteProfile'), kind: ButtonKind.plain, onTap: () => _delete(context, p.name)),
      ],
    );
  }

  Future<void> _delete(BuildContext context, String name) async {
    final model = context.read<ProfileViewModel>();
    final yes = await askLc(
      context,
      danger: true,
      title: context.t('set.deleteProfile'),
      body: context.t('set.deleteProfileAsk', {'name': name}),
      confirm: context.t('action.delete'),
    );
    if (yes) await model.remove();
  }

  Widget _edit(BuildContext context, EditState<ProfileDraft> s, ProfileDraft draft) {
    final model = context.read<ProfileViewModel>();
    void submit() {
      final saved = context.t('set.saved');
      final done = model.submit();
      if (done.saved) context.toast(saved);
      if (done.stopped) showStopSheet(context);
    }

    final error = s.errors['name'];
    return FormColumn(
      children: [
        LcField(
          key: const Key('profile-name'),
          label: context.t('set.profileName'),
          value: draft.name,
          maxLength: Limits.name,
          error: error == null ? null : context.t(error),
          onChanged: (v) => model.change(draft.copyWith(name: v)),
          onSubmitted: (_) => submit(),
        ),
        FamilyFields(
          value: draft.who,
          today: s.today,
          onChanged: (who) => model.change(draft.copyWith(who: who)),
        ),
        if (isOtherAdult(withWho(s.profile, draft.who), s.today)) Muted(context.t('family.consent')),
        Choice(
          label: context.t('set.stage'),
          value: draft.stage,
          options: [for (final x in _stages) (x, context.t('stage.${x.name}'))],
          onChanged: (x) {
            if (x != null) model.change(draft.copyWith(stage: x));
          },
        ),
        if (draft.stage == Stage.pregnant)
          PregnancyDates(
            basis: draft.basis,
            date: draft.pregDate,
            today: s.today,
            onChanged: (basis, date) => model.change(draft.copyWith(basis: basis, pregDate: date)),
          ),
        EditActions(onCancel: model.stop, onSave: submit),
      ],
    );
  }
}
