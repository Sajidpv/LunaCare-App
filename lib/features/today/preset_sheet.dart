/// Port of src/components/PresetSheet.tsx: the period-day preset. Nothing is added without her
/// ticking it.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/daily.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';

const _preset = ['water', 'meal', 'change', 'rest', 'compress', 'stretch'];

/// These two are items of her own, known by their name.
bool _custom(String id) => id == 'compress' || id == 'stretch';

Future<void> showPresetSheet(BuildContext context) async {
  // The card that asked can be gone by the time the sheet closes.
  final root = Navigator.of(context, rootNavigator: true).context;
  final profileId = root.read<SessionCubit>().session!.profile.id;
  final chosen = await showLcSheet<List<String>>(root, title: root.t('daily.preset'), body: (_) => const _PresetBody());
  if (!root.mounted) return;
  final data = root.fresh;
  final profile = data.profiles.where((p) => p.id == profileId).firstOrNull;
  if (profile == null) return;
  // However it was closed, she has been asked.
  final mark = Put(profile.copyWith(daily: () => DailyPrefs(hidden: profile.daily?.hidden ?? false, presetOffered: true)));
  final ops = _ops(root, data, profileId, chosen ?? const []);
  if (ops.isEmpty) {
    unawaited(root.save([mark]));
  } else {
    unawaited(root.run([...ops, mark], root.t('today.noted')));
  }
}

List<Op> _ops(BuildContext context, AppData data, String profileId, List<String> chosen) {
  var order = activeItems(data, profileId).fold(0, (n, i) => i.order > n ? i.order : n);
  return [
    for (final id in chosen)
      Put(switch (data.routines.where((r) => r.profileId == profileId && (r.archived ?? false) && r.kind.name == id).firstOrNull) {
        final old? => old.copyWith(archived: () => false, show: RoutineShow.period, order: ++order),
        null => RoutineItem(
          id: newId(),
          profileId: profileId,
          order: ++order,
          show: RoutineShow.period,
          kind: _custom(id) ? RoutineKind.custom : RoutineKind.values.byName(id),
          name: _custom(id) ? context.t('daily.$id') : null,
          repeat: id != 'stretch',
        ),
      }),
  ];
}

class _PresetBody extends StatefulWidget {
  const _PresetBody();

  @override
  State<_PresetBody> createState() => _PresetBodyState();
}

class _PresetBodyState extends LocalState<_PresetBody> {
  late final _chosen = local(const <String>[]);

  @override
  Widget view(BuildContext context) {
    final AppSession(:data, :profile) = context.session;
    final items = activeItems(data, profile.id);
    bool have(String id) => items.any((i) => _custom(id) ? i.name == context.t('daily.$id') : i.kind.name == id);
    final chosen = _chosen.value;

    return FormColumn(
      children: [
        Text(context.t('daily.presetChoose')),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final id in _preset)
              LcSwitch(
                label: context.t('daily.$id'),
                hint: have(id)
                    ? context.t('daily.presetHave')
                    : id == 'compress'
                    ? context.t('daily.compressNote')
                    : null,
                value: have(id) || chosen.contains(id),
                onChanged: (on) {
                  if (!have(id)) _chosen.value = on ? [...chosen, id] : [...chosen.where((x) => x != id)];
                },
              ),
          ],
        ),
        ActionRow(
          children: [
            LcButton(context.t('daily.presetNotNow'), onTap: () => Navigator.pop(context)),
            LcButton(context.t('action.add'), kind: ButtonKind.primary, onTap: chosen.isEmpty ? null : () => Navigator.pop(context, chosen)),
          ],
        ),
      ],
    );
  }
}
