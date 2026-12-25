/// Settings, "Delete all data": two questions, and in English the word is typed.
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../app/context_actions.dart';
import '../../../core/i18n.dart';
import '../../../domain/models.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/local_state.dart';
import '../../../ui/sheet.dart';

class EraseView extends StatelessWidget {
  const EraseView({super.key});

  Future<void> _ask(BuildContext context) async {
    final store = context.store;
    final title = context.t('set.deleteAll');
    final next = await showLcSheet<bool>(context, title: title, body: (_) => const _Sure());
    if (next != true || !context.mounted) return;
    final yes = await askLc(context, danger: true, title: title, body: context.t('set.deleteAllAsk'), confirm: title);
    if (yes) await store.eraseAll();
  }

  @override
  Widget build(BuildContext context) => FormColumn(
    children: [
      Muted(context.t('set.deleteAllHint')),
      LcButton(context.t('set.deleteAll'), kind: ButtonKind.warn, onTap: () => _ask(context)),
    ],
  );
}

class _Sure extends StatefulWidget {
  const _Sure();
  @override
  State<_Sure> createState() => _SureState();
}

class _SureState extends LocalState<_Sure> {
  late final _typed = local('');
  late final _ticked = local(false);

  @override
  Widget view(BuildContext context) {
    final english = context.lang == Lang.en;
    final ready = english ? _typed.value.trim() == 'DELETE' : _ticked.value;
    return FormColumn(
      children: [
        Text(context.t('set.deleteAllHint')),
        if (english)
          LcField(
            key: const Key('delete-word'),
            label: context.t('set.deleteType'),
            value: _typed.value,
            capitals: TextCapitalization.characters,
            onChanged: (v) => _typed.value = v,
          )
        else
          LcSwitch(label: context.t('set.deleteTick'), value: _ticked.value, onChanged: (v) => _ticked.value = v),
        ActionRow(
          children: [
            LcButton(context.t('action.cancel'), onTap: () => Navigator.pop(context, false)),
            LcButton(context.t('action.next'), kind: ButtonKind.warn, onTap: ready ? () => Navigator.pop(context, true) : null),
          ],
        ),
      ],
    );
  }
}
