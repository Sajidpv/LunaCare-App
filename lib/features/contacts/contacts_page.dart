/// Contacts she types herself, what she told an ASHA, and messages only she sends.
/// Port of src/app/contacts/page.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/page.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/visits.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../shared/ask_list.dart';
import '../visits/care_widgets.dart';
import 'asha_sheet.dart';
import 'contact_sheet.dart';
import 'contacts_view_model.dart';
import 'message_flow.dart';

class ContactsPage extends StatelessWidget {
  const ContactsPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => ContactsViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<ContactsViewModel, ContactsState>(
      builder: (context, state) => LcPage(
        title: context.t('care.contacts'),
        children: [
          Text(context.t('care.notEmergency'), style: context.type.strong),
          // CSS: the paragraphs have no margins, so the buttons follow at once.
          ActionRow(children: [_call(context, '108', 'tel:108'), _call(context, '112', 'tel:112')]),
          Section(children: [Muted(context.t('care.privacy'))]),
          Section(
            index: 0,
            children: [
              if (state.mine.isEmpty) Muted(context.t('care.noContacts')),
              if (state.mine.isNotEmpty) LcList(children: [for (final c in state.mine) _ContactRow(c, key: ValueKey(c.id))]),
              LcButton(context.t('care.addContact'), kind: ButtonKind.primary, wide: true, onTap: () => showContactSheet(context)),
              if (!state.hasAsha)
                Links(
                  children: [LcButton(context.t('care.helpTitle'), kind: ButtonKind.plain, onTap: () => _help(context))],
                ),
              if (state.others.isNotEmpty) ...[
                Heading(context.t('care.copyFrom')),
                Links(
                  children: [
                    for (final (:contact, :from) in state.others)
                      LcButton(
                        context.t('care.copyOne', {'name': contact.name, 'from': from}),
                        key: ValueKey(contact.id),
                        onTap: () => _copy(context, contact),
                      ),
                  ],
                ),
              ],
            ],
          ),
          Section(
            index: 1,
            children: [
              Heading(context.t('care.toTell')),
              AskListView(list: AskList.asha, label: context.t('care.newTell')),
            ],
          ),
          Section(
            index: 2,
            children: [
              Heading(context.t('care.log')),
              if (state.log.isEmpty) Muted(context.t('care.noLog')),
              if (state.log.isNotEmpty)
                LcList(
                  children: [
                    for (final (:entry, :who) in state.log)
                      RowButton(
                        key: ValueKey(entry.id),
                        title: '${formatDate(entry.date, context.lang)}, ${context.t('care.type.${entry.type.name}')}',
                        subs: [
                          [
                            who,
                            entry.told,
                            entry.advised,
                            if (entry.informed ?? false) context.t('care.informed'),
                          ].whereType<String>().where((s) => s.isNotEmpty).join(', '),
                        ],
                        onTap: () => showAshaSheet(context, entry: entry),
                      ),
                  ],
                ),
              Links(children: [LcButton(context.t('care.addLog'), onTap: () => showAshaSheet(context))]),
            ],
          ),
        ],
      ),
    ),
  );
}

Widget _call(BuildContext context, String text, String href) => LcButton(text, href: href, onTap: () => Device.instance.openLink(Uri.parse(href)));

Future<void> _help(BuildContext context) => showLcSheet<void>(
  context,
  title: context.t('care.helpTitle'),
  body: (context) => FormColumn(
    children: [
      Text(context.t('care.help')),
      Text(context.t('care.jphn')),
      Text(context.t('care.notEmergency'), style: context.type.strong),
    ],
  ),
);

/// The same person for this profile, after a question.
Future<void> _copy(BuildContext context, Contact contact) async {
  final yes = await askLc(context, title: context.t('care.copyFrom'), body: '${contact.name} ${contact.phone ?? ''}', confirm: context.t('care.add'));
  if (!yes || !context.mounted) return;
  final profile = context.read<SessionCubit>().session!.profile;
  unawaited(context.run([Put(contact.copyWith(id: newId(), profileId: profile.id))], context.t('care.saved')));
}

class _ContactRow extends StatelessWidget {
  const _ContactRow(this.contact, {super.key});
  final Contact contact;

  @override
  Widget build(BuildContext context) {
    final c = contact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s2,
      children: [
        RowButton(
          title: c.name,
          subs: [
            [context.t('care.role.${c.role.name}'), c.phone, c.place, c.note].whereType<String>().where((s) => s.isNotEmpty).join(', '),
          ],
          onTap: () => showContactSheet(context, contact: c),
        ),
        Links(
          children: [
            if (c.phone case final phone?) _call(context, context.t('care.call', {'name': c.name}), telHref(phone)),
            LcButton(context.t('care.prepare'), onTap: () => showMessageFlow(context, c)),
            if (c.role == ContactRole.asha || c.role == ContactRole.jphn)
              LcButton(context.t('care.helpTitle'), kind: ButtonKind.plain, onTap: () => _help(context)),
          ],
        ),
      ],
    );
  }
}
