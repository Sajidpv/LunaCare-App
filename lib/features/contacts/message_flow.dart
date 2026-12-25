/// Choose, then see and edit the exact text. Nothing is preselected, sent or logged by itself.
/// Port of `Message` of src/app/contacts/page.tsx: three sheets, one after another.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/visits.dart';
import '../../ui/controls.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import '../shared/share_sheet.dart';

Future<void> showMessageFlow(BuildContext context, Contact contact) async {
  final chosen = await showLcSheet<List<String>>(context, title: context.t('care.prepare'), body: (_) => _Pick(contact));
  if (chosen == null || !context.mounted) return;
  final me = context.read<SessionCubit>().session!.profile.name;
  var used = false;
  await showShareSheet(
    context,
    initial: [
      context.t('care.message', {'name': contact.name, 'me': me}),
      ...chosen,
    ].join('\n'),
    onUsed: () => used = true,
  );
  if (!used || !context.mounted) return;

  // Asked only after she shared or copied it.
  final add = await showLcSheet<bool>(
    context,
    title: context.t('care.didSend'),
    body: (context) => ActionRow(
      children: [
        LcButton(context.t('care.no'), onTap: () => Navigator.pop(context, false)),
        LcButton(context.t('care.addLog'), kind: ButtonKind.primary, onTap: () => Navigator.pop(context, true)),
      ],
    ),
  );
  if (add != true || !context.mounted) return;
  final AppSession(:profile, :today) = context.read<SessionCubit>().session!;
  unawaited(
    context.run([
      Put(
        AshaEntry(id: newId(), profileId: profile.id, date: today, contactId: contact.id, type: AshaType.told, told: chosen.isEmpty ? null : chosen.join('\n')),
      ),
    ], context.t('care.saved')),
  );
}

/// What to add to the message. Its answer is the chosen lines.
class _Pick extends StatefulWidget {
  const _Pick(this.contact);
  final Contact contact;

  @override
  State<_Pick> createState() => _PickState();
}

class _PickState extends LocalState<_Pick> {
  late final _ticked = local(const <String>[]);

  @override
  Widget view(BuildContext context) {
    final AppSession(:data, :profile) = context.session;
    final items = [
      for (final a in asksFor(data, profile.id, AskList.asha))
        if (!a.done) a,
    ];
    final ticked = _ticked.value;
    return FormColumn(
      children: [
        Text('${context.t('care.to')}: ${widget.contact.name}'),
        if (items.isNotEmpty) ...[
          Text(context.t('care.pickItems')),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in items)
                LcSwitch(
                  key: ValueKey(a.id),
                  label: a.text,
                  value: ticked.contains(a.id),
                  onChanged: (on) => _ticked.value = on ? [...ticked, a.id] : [...ticked.where((x) => x != a.id)],
                ),
            ],
          ),
        ],
        LcButton(
          context.t('care.next2'),
          kind: ButtonKind.primary,
          onTap: () => Navigator.pop(context, [
            for (final a in items)
              if (ticked.contains(a.id)) a.text,
          ]),
        ),
      ],
    );
  }
}
