/// What follows "Stop pregnancy mode", and the page for when a pregnancy has ended.
/// Port of src/components/preg/StopSheets.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/sort.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import 'common.dart';

Future<void> showStopSheet(BuildContext context) => showLcSheet<void>(context, title: context.t('pg.removeTitle'), body: (_) => const _Stopped());

Future<void> showLossSheet(BuildContext context) => showLcSheet<void>(context, title: context.t('set.lossLink'), body: (_) => const _Loss());

class _Loss extends StatelessWidget {
  const _Loss();

  @override
  Widget build(BuildContext context) => FormColumn(
    children: [
      for (var n = 1; n <= 3; n++) Text(context.t('pg.loss$n')),
      Text(context.t('pg.loss4'), style: context.type.strong),
      const CallButtons(),
      Text(context.t('pg.loss5')),
      Text(context.t('pg.loss6')),
    ],
  );
}

class _Stopped extends StatefulWidget {
  const _Stopped();

  @override
  State<_Stopped> createState() => _StoppedState();
}

class _StoppedState extends LocalState<_Stopped> {
  late final _ticked = local(const <String>[]);

  void _remove() {
    context.run([for (final id in _ticked.value) Remove(Kind.plans, id)], context.t('care.deleted'));
    Navigator.pop(context);
  }

  /// In place of this sheet, not on top of it.
  void _loss() {
    final under = Navigator.of(context, rootNavigator: true);
    under.pop();
    showLossSheet(under.context);
  }

  @override
  Widget view(BuildContext context) {
    final session = context.session;
    final upcoming = stableSorted(
      session.data.plans.where((p) => p.profileId == session.profile.id && p.kind == PlanKind.appointment && p.end.compareTo(session.today) >= 0),
      (a, b) => a.start.compareTo(b.start),
    );
    final ticked = _ticked.value;
    return FormColumn(
      children: [
        if (upcoming.isEmpty) Text(context.t('pg.noUpcoming')),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final p in upcoming)
              LcSwitch(
                key: ValueKey(p.id),
                label: '${p.title}, ${formatRange(p.start, p.end, context.lang)}',
                value: ticked.contains(p.id),
                onChanged: (on) => _ticked.value = on ? [...ticked, p.id] : [...ticked.where((x) => x != p.id)],
              ),
          ],
        ),
        Muted(context.t('pg.removePhone')),
        ActionRow(
          children: [
            LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
            if (upcoming.isNotEmpty) LcButton(context.t('pg.remove'), kind: ButtonKind.primary, onTap: ticked.isEmpty ? null : _remove),
          ],
        ),
        LcButton(context.t('set.lossLink'), kind: ButtonKind.plain, wide: true, onTap: _loss),
      ],
    );
  }
}
