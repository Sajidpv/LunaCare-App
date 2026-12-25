/// Port of the Picker of src/components/contra/Page.tsx.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../shared/pin_ask.dart';
import 'picker_view_model.dart';

/// True when the PIN question should follow.
Future<bool> showMethodPicker(BuildContext context) async =>
    await showLcSheet<bool>(
      context,
      title: context.t('contra.which'),
      body: (context) => BlocProvider(create: (context) => PickerViewModel(context.read<SessionCubit>().session!.today), child: const _Picker()),
    ) ??
    false;

class _Picker extends StatelessWidget {
  const _Picker();

  @override
  Widget build(BuildContext context) => BlocBuilder<PickerViewModel, PickerState>(
    builder: (context, state) {
      final vm = context.read<PickerViewModel>();
      // In the order of the names in her language: no method is put first as better.
      final options = [for (final m in MethodId.values) (m, context.t('contra.m.${m.name}'))]..sort((a, b) => a.$2.toLowerCase().compareTo(b.$2.toLowerCase()));

      void submit() {
        final profile = context.read<SessionCubit>().session!.profile;
        final next = vm.apply(context.fresh, profile);
        final ask = shouldAskPin(context, profile);
        context.save([Put(ask ? markPinAsked(next) : next)]);
        Navigator.pop(context, ask);
      }

      return FormColumn(
        children: [
          LcSelect<MethodId?>(label: context.t('contra.method'), value: state.method, options: [(null, '—'), ...options], onChanged: vm.method),
          DateField(label: context.t('contra.start'), value: state.start, max: state.today, onChanged: vm.start),
          if (state.method == MethodId.injection) ...[
            Choice<bool>(
              label: context.t('contra.brand'),
              value: state.kind == MethodKind.antara,
              onChanged: (v) => vm.brand(v ?? false),
              options: [(true, context.t('contra.antara')), (false, context.t('contra.otherBrand'))],
            ),
            DateField(label: context.t('contra.lastShot'), value: state.shot.isEmpty ? state.start : state.shot, max: state.today, onChanged: vm.shot),
            DateField(label: context.t('contra.nextShot'), value: state.due, max: state.ahead, onChanged: vm.due),
          ],
          if (state.method == MethodId.copper) ...[
            Choice<MethodKind>(
              label: context.t('contra.type'),
              value: state.copperKind,
              onChanged: (v) {
                if (v != null) vm.copper(v);
              },
              options: [(MethodKind.cu380a, context.t('contra.cu380a')), (MethodKind.cu375, context.t('contra.cu375'))],
            ),
            LcSwitch(label: context.t('contra.afterBirth'), value: state.afterBirth, onChanged: vm.afterBirth),
          ],
          if (state.dated) DateField(label: context.t('contra.replaceBy'), value: state.replace, max: state.ahead, onChanged: vm.replaceBy),
          if (state.method == MethodId.lam) DateField(label: context.t('contra.birth'), value: state.birth, max: state.today, onChanged: vm.birth),
          Text(context.t('contra.changeNote'), style: context.type.small),
          ActionRow(
            children: [
              LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
              LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: state.valid ? submit : null),
            ],
          ),
        ],
      );
    },
  );
}
