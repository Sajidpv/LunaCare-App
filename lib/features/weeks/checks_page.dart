/// Port of src/app/weeks/checks/page.tsx: the four check-ups and the birth plan.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/context_actions.dart';
import '../../app/navigation.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/ics.dart';
import '../../domain/models.dart';
import '../../domain/pregnancy/checks.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import 'checks_view_model.dart';
import 'common.dart';

class ChecksPage extends StatelessWidget {
  const ChecksPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => ChecksViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<ChecksViewModel, ChecksState>(
      builder: (context, state) {
        final lang = context.lang;
        final vm = context.read<ChecksViewModel>();
        return PregPage(
          title: context.t('pg.checks'),
          children: [
            Text(context.t('pg.checksFirst')),
            for (final (i, row) in state.rows.indexed)
              Section(
                key: ValueKey(row.slot),
                index: i,
                panel: true,
                title: context.t('pg.v${i + 1}'),
                children: [
                  if (row.from.isNotEmpty) Muted(formatRange(row.from, row.to, lang)),
                  Text(context.t('pg.v${i + 1}has')),
                  if (row.passed) Text(context.t('pg.canGo'), style: context.type.strong),
                  if (row.plan case final plan?) ...[
                    Text(context.t('pg.booked', {'date': formatDate(plan.start, lang)})),
                    LcSwitch(label: context.t('pg.done'), value: plan.done ?? false, onChanged: (on) => context.save(vm.done(plan, on))),
                  ],
                  Links(
                    children: [
                      LcButton(context.t('pg.addDate'), onTap: () => _addDate(context, vm, i + 1)),
                      if (row.plan case final plan?) LcButton(context.t('pg.toCalendar'), onTap: () => _toCalendar(context, plan)),
                      LcButton(context.t('pg.said'), href: '${Routes.visits}?add=1', onTap: () => context.open('${Routes.visits}?add=1')),
                    ],
                  ),
                ],
              ),
            Section(children: [for (var n = 1; n <= 5; n++) Text(context.t('pg.n$n'))]),
            Section(
              title: context.t('pg.birth'),
              children: [
                for (final item in birthItems)
                  LcSwitch(label: context.t('pg.b.$item'), value: state.ticked.contains(item), onChanged: (on) => context.save(vm.birth(item, on))),
              ],
            ),
          ],
        );
      },
    ),
  );

  static Future<void> _toCalendar(BuildContext context, Plan plan) async {
    final title = context.t('care.reminder');
    LockHold.hold();
    await Device.instance.saveFile('lunacare-reminders.ics', buildIcs([planEvent(plan, title)], DateTime.now()), 'text/calendar');
  }

  static Future<void> _addDate(BuildContext context, ChecksViewModel vm, int n) => showLcSheet<void>(
    context,
    title: context.t('pg.addDate'),
    body: (context) => _DateSheet(vm: vm, n: n),
  );
}

class _DateSheet extends StatefulWidget {
  const _DateSheet({required this.vm, required this.n});
  final ChecksViewModel vm;
  final int n;
  @override
  State<_DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends LocalState<_DateSheet> {
  late final _date = local(widget.vm.state.rows[widget.n - 1].plan?.start ?? '');

  void _save() {
    context.run(widget.vm.dated(widget.n, _date.value, context.t('pg.visitTitle', {'n': widget.n})), context.t('today.noted'));
    Navigator.pop(context);
  }

  @override
  Widget view(BuildContext context) {
    final max = widget.vm.state.lastDate;
    final date = _date.value;
    return FormColumn(
      children: [
        DateField(label: context.t('pg.date'), value: date, max: max, onChanged: (d) => _date.value = d),
        ActionRow(
          children: [
            LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: date.isEmpty || date.compareTo(max) > 0 ? null : _save),
          ],
        ),
      ],
    );
  }
}
