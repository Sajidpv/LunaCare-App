/// One large button per product, the last used first, and what a tap records. Port of
/// src/components/prod/ChangeSheet.tsx and useChange.ts.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/actions.dart';
import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/daily.dart';
import '../../domain/models.dart';
import '../../domain/products.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../today/entry_sheet.dart';

/// Which product was changed. "Edit" on the message opens the entry.
Future<void> showChangeSheet(BuildContext context) {
  // The message outlives this sheet and the row that opened it.
  final root = Navigator.of(context, rootNavigator: true).context;
  return showLcSheet<void>(
    context,
    title: context.t('prod.pick'),
    body: (context) {
      final AppSession(:data, :profile) = context.session;
      final list = lastUsedFirst(data, profile);
      void change(ProductId p, {bool out = false}) {
        unawaited(recordChange(context, p, out: out, edit: out ? null : (tick) => unawaited(showTickSheet(root, tick))));
        Navigator.pop(context);
      }

      return FormColumn(
        gap: Space.s2,
        children: [
          for (final p in list) LcButton(context.t('prod.did.${p.name}'), wide: true, onTap: () => change(p)),
          for (final p in list)
            if (p == ProductId.cup || p == ProductId.tampon)
              LcButton(context.t('prod.takeOut', {'name': context.t('prod.${p.name}')}), kind: ButtonKind.plain, wide: true, onTap: () => change(p, out: true)),
        ],
      );
    },
  );
}

/// Records a change, or that something was taken out, with the same Undo as every list row.
Future<void> recordChange(BuildContext context, ProductId product, {bool out = false, void Function(RoutineTick tick)? edit}) async {
  final AppSession(:profile, :today) = context.read<SessionCubit>().session!;
  final data = context.fresh;
  final item = data.routines.where((r) => r.profileId == profile.id && r.kind == RoutineKind.change).firstOrNull;
  if (item == null) return;
  final time = timeLocal();
  final tick = RoutineTick(id: newId(), profileId: profile.id, itemId: item.id, date: today, time: time, product: product, out: out ? true : null);
  final name = out ? '${context.t('prod.${product.name}')}: ${context.t('prod.out')}' : context.t('prod.did.${product.name}');
  await context.run(
    addTick(data, item, tick),
    context.t('daily.added', {'name': name, 'time': formatTime(time, context.lang)}),
    more: [if (edit != null) ToastAction(context.t('action.edit'), () => edit(tick))],
  );
}
