/// A contact, added or edited. Port of `ContactSheet` of src/app/contacts/page.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import 'contact_view_model.dart';

Future<void> showContactSheet(BuildContext context, {Contact? contact}) => showLcSheet<void>(
  context,
  title: context.t('care.contact'),
  body: (_) => BlocProvider(
    create: (_) => ContactViewModel(contact: contact),
    child: BlocBuilder<ContactViewModel, ContactForm>(builder: (context, form) => _ContactFields(form)),
  ),
);

class _ContactFields extends StatelessWidget {
  const _ContactFields(this.form);
  final ContactForm form;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<ContactViewModel>();
    final profile = context.session.profile;
    String t(String key) => context.t(key);
    return FormColumn(
      children: [
        Choice<ContactRole>(
          label: t('care.role'),
          value: form.role,
          onChanged: (v) {
            if (v != null) vm.set((f) => f.copyWith(role: v));
          },
          options: [for (final r in ContactRole.values) (r, t('care.role.${r.name}'))],
        ),
        LcField(
          label: t('care.name'),
          value: form.name,
          maxLength: Limits.place,
          onChanged: (v) => vm.set((f) => f.copyWith(name: v)),
        ),
        LcField(
          label: t('care.phone'),
          value: form.phone,
          maxLength: 20,
          keyboard: TextInputType.phone,
          error: form.badPhone ? t('care.badPhone') : null,
          onChanged: (v) => vm.set((f) => f.copyWith(phone: v)),
        ),
        LcField(
          label: t('care.where'),
          value: form.place,
          maxLength: Limits.place,
          onChanged: (v) => vm.set((f) => f.copyWith(place: v)),
        ),
        LcField(
          label: t('care.note'),
          value: form.note,
          maxLength: Limits.note,
          lines: 3,
          onChanged: (v) => vm.set((f) => f.copyWith(note: v)),
        ),
        ActionRow(
          children: [
            if (vm.contact != null)
              LcButton(
                t('care.delete'),
                onTap: () {
                  unawaited(context.run(vm.remove(), t('care.deleted')));
                  Navigator.pop(context);
                },
              )
            else
              LcButton(t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(
              t('care.save'),
              kind: ButtonKind.primary,
              onTap: form.valid
                  ? () {
                      unawaited(context.run(vm.save(profile.id), t('care.saved')));
                      Navigator.pop(context);
                    }
                  : null,
            ),
          ],
        ),
      ],
    );
  }
}
