/// "What I use": the row, and the sheet with reminders, stock links and dates.
/// Port of src/components/prod/WhatIUse.tsx and prod/calendar.ts.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/ics.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/paths.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';

/// One timed event, some hours from a change, with a neutral title.
Future<void> addReminder(String profileId, {required ISODate date, required String time, required int hours, required String title}) async {
  final total = int.parse(time.substring(0, 2)) * 60 + int.parse(time.substring(3)) + hours * 60;
  String two(int n) => '$n'.padLeft(2, '0');
  LockHold.hold();
  await Device.instance.saveFile(
    'lunacare-reminder.ics',
    buildIcs([
      IcsEvent(uid: 'prod-$profileId@thinkal', title: title, start: addDays(date, total ~/ 1440), time: '${two(total ~/ 60 % 24)}:${two(total % 60)}'),
    ], DateTime.now()),
    'text/calendar',
  );
}

const _icons = {
  ProductId.pad: LcIcons.layers,
  ProductId.cup: LcIcons.cupSoda,
  ProductId.tampon: LcIcons.pipette,
  ProductId.cloth: LcIcons.rows3,
  ProductId.underwear: LcIcons.shirt,
};

class WhatIUse extends StatelessWidget {
  const WhatIUse({super.key});

  @override
  Widget build(BuildContext context) {
    final using = context.session.profile.products?.using ?? const <ProductId>[];
    return TestId(
      'what-i-use',
      key: const Key('what-i-use'),
      child: Row(
        spacing: Space.s2,
        children: [
          Expanded(
            child: TitleSub(
              title: context.t('prod.title'),
              sub: using.isEmpty ? context.t('prod.none') : using.map((p) => context.t('prod.${p.name}')).join(', '),
            ),
          ),
          LcButton(context.t('action.edit'), label: '${context.t('action.edit')}: ${context.t('prod.title')}', onTap: () => showWhatIUseSheet(context)),
        ],
      ),
    );
  }
}

Future<void> showWhatIUseSheet(BuildContext context) => showLcSheet<void>(context, title: context.t('prod.title'), body: (_) => const _Edit());

class _Edit extends StatefulWidget {
  const _Edit();

  @override
  State<_Edit> createState() => _EditState();
}

/// Entries that are switched off are not kept.
Map<ProductId, T>? _clean<T>(Map<ProductId, T>? map) => map == null || map.isEmpty ? null : map;

/// [map] with [key] set, or without it.
Map<ProductId, T> _with<T>(Map<ProductId, T>? map, ProductId key, T? value) => {
  for (final e in (map ?? <ProductId, T>{}).entries)
    if (e.key != key) e.key: e.value,
  key: ?value,
};

class _EditState extends LocalState<_Edit> {
  late final _draft = local<Products>(context.read<SessionCubit>().session!.profile.products ?? const Products(using: []));

  void _save() {
    final profile = context.read<SessionCubit>().session!.profile;
    final d = _draft.value;
    final cup = d.cup;
    final asks = cup?.askAmount == true ? true : null;
    final value = Products(
      using: d.using,
      adult: d.adult,
      remindH: _clean(d.remindH),
      supply: _clean(d.supply),
      cup: cup == null || (cup.startedOn == null && cup.boiledOn == null && cup.replaceOn == null && asks == null) ? null : cup.copyWith(askAmount: () => asks),
      washable: d.washable,
    );
    final toast = context.toast;
    final noted = context.t('today.noted');
    unawaited(context.save([Put(profile.copyWith(products: () => value))]).then((ok) => ok ? toast(noted) : null));
    Navigator.pop(context);
  }

  Widget _section(BuildContext context, ProductId p) {
    final AppSession(:data, :profile, :today) = context.session;
    final draft = _draft.value;
    String t(String key) => context.t(key);
    final limits = remindLimits[p]!;
    final hours = draft.remindH?[p];
    void setHours(int? n) => _draft.value = draft.copyWith(remindH: () => _with(draft.remindH, p, n));
    final cup = draft.cup ?? const CupInfo();
    final supplies = [
      for (final i in data.items)
        if (i.profileId == profile.id && i.kind == ItemKind.supply && !(i.archived ?? false)) i,
    ];
    final linked = data.routines.where((r) => r.profileId == profile.id && r.kind == RoutineKind.change).firstOrNull?.supplyId ?? '';
    final later = '${int.parse(today.substring(0, 4)) + 15}${today.substring(4)}';
    final washed = p == ProductId.cloth || p == ProductId.underwear;

    return Details(
      key: ValueKey(p),
      summary: t('prod.${p.name}'),
      children: [
        FormColumn(
          children: [
            Muted(t('prod.fact.${p.name}')),
            LcSwitch(label: t('prod.remind'), value: hours != null, onChanged: (on) => setHours(on ? limits.start ?? 4 : null)),
            if (hours != null) ...[
              LcStepper(label: t('prod.hours'), value: hours, min: limits.min, max: limits.max, onChanged: (n) => setHours(n ?? limits.min)),
              Muted(t('prod.noAlert')),
              LcButton(
                t('prod.addCal'),
                onTap: () => unawaited(addReminder(profile.id, date: today, time: timeLocal(), hours: hours, title: t('prod.icsTitle'))),
              ),
            ],
            if ((p == ProductId.pad || p == ProductId.tampon) && supplies.isNotEmpty)
              LcSelect<String>(
                label: t('prod.stock'),
                value: draft.supply?[p] ?? (p == ProductId.pad ? linked : ''),
                onChanged: (id) => _draft.value = draft.copyWith(supply: () => _with(draft.supply, p, id.isEmpty ? null : id)),
                options: [('', t('prod.noStock')), for (final i in supplies) (i.id, i.name)],
              ),
            if (p == ProductId.cup) ...[
              Text(t('prod.sleep')),
              DateField(
                label: t('prod.startedOn'),
                value: cup.startedOn ?? '',
                max: today,
                onChanged: (v) => _draft.value = draft.copyWith(cup: () => cup.copyWith(startedOn: () => v.isEmpty ? null : v)),
              ),
              DateField(
                label: t('prod.replace'),
                value: cup.replaceOn ?? '',
                max: later,
                onChanged: (v) => _draft.value = draft.copyWith(cup: () => cup.copyWith(replaceOn: () => v.isEmpty ? null : v)),
              ),
              LcSwitch(
                label: t('prod.askAmount'),
                value: cup.askAmount ?? false,
                onChanged: (v) => _draft.value = draft.copyWith(cup: () => cup.copyWith(askAmount: () => v)),
              ),
            ],
            if (washed) ...[
              if (p == ProductId.cloth) Text(t('prod.washed')),
              DateField(
                label: t('prod.replace'),
                value: draft.washable?[p]?.replaceOn ?? '',
                max: later,
                onChanged: (v) => _draft.value = draft.copyWith(washable: () => _with(draft.washable, p, WashInfo(replaceOn: v.isEmpty ? null : v))),
              ),
            ],
          ],
        ),
      ],
    );
  }

  @override
  Widget view(BuildContext context) {
    final profile = context.session.profile;
    final draft = _draft.value;
    return FormColumn(
      children: [
        Multi<ProductId>(
          label: context.t('prod.hint'),
          value: draft.using,
          onChanged: (using) => _draft.value = draft.copyWith(using: using),
          options: [
            for (final p in ProductId.values)
              (
                p,
                Builder(
                  builder: (context) => Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: Space.s2,
                    children: [
                      LcIcon(_icons[p]!, size: 18),
                      Flexible(child: Text(context.t('prod.${p.name}'))),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (profile.birthYear == null && profile.stage != Stage.firstPeriods)
          Choice<bool>(
            label: context.t('prod.adult'),
            value: draft.adult,
            onChanged: (v) {
              if (v != null) _draft.value = draft.copyWith(adult: () => v);
            },
            options: [(true, context.t('action.yes')), (false, context.t('action.no'))],
          ),
        for (final p in draft.using) _section(context, p),
        ActionRow(
          children: [
            LcButton(context.t('action.cancel'), onTap: () => Navigator.pop(context)),
            LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: _save),
          ],
        ),
      ],
    );
  }
}
