/// Drawn in place of the whole app while it is locked.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n.dart';
import '../../data/crypto.dart';
import '../../data/store.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import 'code_step.dart';
import 'lock_view_model.dart';

class LockPage extends StatelessWidget {
  const LockPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => LockCubit(context.read<LunaStore>()),
    child: BlocBuilder<LockCubit, LockScreenState>(
      builder: (context, s) => FormColumn(
        children: [
          Heading(context.t('app.name'), style: context.type.title, level: 1),
          ...switch (s.view) {
            LockView.pin => _pin(context, s),
            LockView.forgot => _forgot(context, s),
            LockView.code => [
              CodeStep(code: s.fresh, busy: s.busy, onDone: context.read<LockCubit>().recover, onCancel: () => context.read<LockCubit>().show(LockView.forgot)),
            ],
          },
        ],
      ),
    ),
  );

  List<Widget> _pin(BuildContext context, LockScreenState s) {
    final cubit = context.read<LockCubit>();
    return [
      Text(context.t('lock.title')),
      LcField.pin(
        key: const Key('pin'),
        label: context.t('lock.pin'),
        value: s.pin,
        error: s.error == null ? null : context.t(s.error!),
        autofocus: true,
        onChanged: cubit.typePin,
        onSubmitted: (_) => cubit.unlock(),
      ),
      if (s.busy) Semantics(liveRegion: true, child: Text(context.t('lock.working'))),
      Ticking(
        builder: (context) {
          final wait = ((s.retryAt - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
          return FormColumn(
            children: [
              if (wait > 0) Text(context.t('lock.wait', {'seconds': wait})),
              LcButton(context.t('lock.unlock'), kind: ButtonKind.primary, wide: true, onTap: !isValidPin(s.pin) || s.busy || wait > 0 ? null : cubit.unlock),
            ],
          );
        },
      ),
      LcButton(context.t('lock.forgot'), kind: ButtonKind.plain, onTap: () => cubit.show(LockView.forgot)),
    ];
  }

  List<Widget> _forgot(BuildContext context, LockScreenState s) {
    final cubit = context.read<LockCubit>();
    return [
      LcField(label: context.t('lock.code'), value: s.code, maxLength: 40, capitals: TextCapitalization.characters, onChanged: cubit.typeCode),
      LcField.pin(label: context.t('lock.newPin'), value: s.next, onChanged: cubit.typeNext),
      LcField.pin(label: context.t('lock.repeatPin'), value: s.again, onChanged: cubit.typeAgain),
      if (s.error != null) FormError(context.t(s.error!)),
      LcButton(
        context.t('action.next'),
        kind: ButtonKind.primary,
        wide: true,
        onTap: s.code.isEmpty || s.next.isEmpty || s.again.isEmpty ? null : cubit.chooseCode,
      ),
      LcButton(context.t('action.back'), kind: ButtonKind.plain, onTap: () => cubit.show(LockView.pin)),
      Muted(context.t('lock.noCode')),
      LcButton(
        context.t('lock.erase'),
        kind: ButtonKind.warn,
        wide: true,
        onTap: () async {
          if (await askLc(context, danger: true, title: context.t('lock.erase'), body: context.t('lock.eraseAsk'), confirm: context.t('lock.erase'))) {
            await cubit.erase();
          }
        },
      ),
    ];
  }
}
