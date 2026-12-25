/// Port of src/components/contra/Settings.tsx SexSettings: deleting every sex note.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../domain/contra.dart';
import '../../../domain/ops.dart';
import '../../../ui/controls.dart';
import '../../../ui/sheet.dart';

class SexSettings extends StatelessWidget {
  const SexSettings({super.key});

  Future<void> _delete(BuildContext context) async {
    final removed = context.t('daily.removed');
    final yes = await askLc(context, title: context.t('sex.delete'), body: context.t('sex.deleteAsk'), confirm: context.t('action.delete'), danger: true);
    if (!yes || !context.mounted) return;
    final profile = context.read<SessionCubit>().session!.profile;
    final ops = <Op>[
      for (final log in context.fresh.logs)
        if (log.profileId == profile.id && hasSexNotes([log])) Put(withoutSexNotes(log)),
    ];
    await context.actions.run(ops, removed, undo: context.t('action.undo'));
  }

  @override
  Widget build(BuildContext context) {
    if (!hasSexNotes(context.session.logs.toList())) return const SizedBox.shrink();
    return LcButton(context.t('sex.delete'), kind: ButtonKind.plain, onTap: () => _delete(context));
  }
}
