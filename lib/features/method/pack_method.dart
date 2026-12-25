/// Port of src/components/contra/Settings.tsx PackMethod: after a contraception pill pack is
/// saved, which pill it is. Never chosen for her.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/contra.dart';
import '../../domain/cycle/method.dart';
import '../../domain/gates.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';

Future<void> showPackMethodSheet(BuildContext context, {required String itemId, required ISODate start}) async {
  final AppSession(:profile, :today) = context.read<SessionCubit>().session!;
  // Under 18, or age not known: only the old question, and no method record.
  if (adultGate(profile, today) != Gate.ok) {
    final yes = await askLc(context, title: context.t('pack.title'), body: context.t('pack.hormonal'), confirm: context.t('action.yes'));
    if (yes && context.mounted) await context.save([Put(profile.copyWith(hormonal: true))]);
    return;
  }
  await showLcSheet<void>(
    context,
    title: context.t('contra.which'),
    body: (context) => FormColumn(
      children: [
        Text(context.t('contra.fromPack')),
        if (currentUse(profile) != null) Text(context.t('contra.changeNote'), style: context.type.small),
        ActionRow(
          children: [
            for (final method in pillMethods)
              LcButton(
                context.t('contra.m.${method.name}'),
                onTap: () {
                  context.save([
                    Put(setMethod(profile, MethodUse(id: newId(), method: method, start: start, itemIds: [itemId]))),
                  ]);
                  Navigator.pop(context);
                },
              ),
            LcButton(context.t('ec.notNow'), kind: ButtonKind.plain, onTap: () => Navigator.pop(context)),
          ],
        ),
      ],
    ),
  );
}
