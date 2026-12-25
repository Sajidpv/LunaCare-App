/// Port of src/components/mode/Symptoms.tsx: the short list in the log, and the picker behind
/// "All symptoms". Choosing never shows a cause, advice or result, and what she types in the
/// search box is not stored.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';

// TODO(D2): these are src/lib/symptoms.ts. Use domain/symptoms.dart once it is there.
const _groups = <String, List<SymptomId>>{
  'pain': [
    SymptomId.cramps,
    SymptomId.headache,
    SymptomId.backPain,
    SymptomId.legPain,
    SymptomId.breastTenderness,
    SymptomId.pelvicPain,
    SymptomId.jointPain,
    SymptomId.muscleAches,
  ],
  'stomach': [SymptomId.bloating, SymptomId.nausea, SymptomId.diarrhoea, SymptomId.constipation, SymptomId.cravings, SymptomId.appetiteChange],
  'energy': [SymptomId.tiredness, SymptomId.poorSleep, SymptomId.dizziness, SymptomId.brainFog],
  'heat': [SymptomId.hotFlush, SymptomId.nightSweats, SymptomId.palpitations],
  'skin': [SymptomId.acne, SymptomId.greasyHair, SymptomId.drySkin, SymptomId.hairThinning],
  'urine': [
    SymptomId.dischargeChange,
    SymptomId.vaginalDryness,
    SymptomId.itching,
    SymptomId.painPeeing,
    SymptomId.peeOften,
    SymptomId.urineLeak,
    SymptomId.painfulSex,
  ],
};

/// Asked first while perimenopause notes are on.
const _periFirst = [SymptomId.hotFlush, SymptomId.nightSweats, SymptomId.poorSleep, SymptomId.jointPain];

/// Painful sex is offered only where intimacy is.
List<SymptomId> _offered(bool intimacy) => [
  for (final s in SymptomId.values)
    if (intimacy || s != SymptomId.painfulSex) s,
];

/// Up to 8 she used most in 90 days, filled from the first of the list.
List<SymptomId> _shortList(Iterable<DayLog> logs, ISODate today, bool peri, bool intimacy) {
  final since = addDays(today, -89);
  final recent = logs.where((l) => l.date.compareTo(since) >= 0 && l.date.compareTo(today) <= 0).toList();
  final all = _offered(intimacy);
  final used = [for (final id in all) (id, recent.where((l) => l.symptoms.contains(id)).length)].where((e) => e.$2 > 0).toList()
    // Equal counts keep the order of the list.
    ..sort((a, b) => a.$2 != b.$2 ? b.$2 - a.$2 : a.$1.index - b.$1.index);
  return <SymptomId>{if (peri) ..._periFirst, for (final e in used) e.$1, if (peri) ..._periFirst, ...all}.take(8).toList();
}

/// Malayalam vowel signs may be typed as two parts: join them, as `normalize('NFC')` does.
String _fold(String text) =>
    text.replaceAll('\u0D46\u0D3E', '\u0D4A').replaceAll('\u0D47\u0D3E', '\u0D4B').replaceAll('\u0D46\u0D57', '\u0D4C').toLowerCase().trim();

/// What the field reads and changes: the view model of the form it is in.
abstract interface class SymptomModel {
  /// Says when one of these has changed.
  Stream<Object?> get stream;
  List<SymptomId> get symptoms;
  List<String> get custom;
  List<String> get ownList;

  /// Whether symptoms about intimacy are offered.
  bool get intimacy;
  void setSymptoms(List<SymptomId> value);
  void setCustom(List<String> value);
  void addOwn(String name);
}

class SymptomField extends StatefulWidget {
  const SymptomField({super.key, required this.model});
  final SymptomModel model;

  @override
  State<SymptomField> createState() => _SymptomFieldState();
}

class _SymptomFieldState extends State<SymptomField> {
  /// Chosen once, so that the chips do not move while she taps.
  late final List<SymptomId> _short;

  @override
  void initState() {
    super.initState();
    final s = context.read<SessionCubit>().session!;
    _short = _shortList(s.logs, s.today, s.profile.peri?.on ?? false, widget.model.intimacy);
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    return FormColumn(
      children: [
        Multi<SymptomId>(
          label: context.t('log.symptoms'),
          value: model.symptoms,
          onChanged: model.setSymptoms,
          options: [
            for (final s in <SymptomId>{..._short, ...model.symptoms}) (s, context.t('symptom.${s.name}')),
          ],
        ),
        LcButton(
          context.t('sym.all'),
          wide: true,
          onTap: () => showLcSheet<void>(context, title: context.t('sym.all'), body: (_) => _Picker(model)),
        ),
      ],
    );
  }
}

class _Picker extends StatefulWidget {
  const _Picker(this.model);
  final SymptomModel model;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends LocalState<_Picker> {
  late final _text = local('');

  @override
  Widget view(BuildContext context) => StreamBuilder<Object?>(stream: widget.model.stream, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final model = widget.model;
    final text = _text.value;
    final all = _offered(model.intimacy);
    String name(SymptomId s) => context.t('symptom.${s.name}');
    List<(SymptomId, Object)> options(Iterable<SymptomId> list) => [for (final s in list) (s, name(s))];
    // Choosing within one list leaves the others as they are.
    void Function(List<SymptomId>) pick(List<SymptomId> list) =>
        (chosen) => model.setSymptoms([...model.symptoms.where((s) => !list.contains(s)), ...chosen]);
    final query = _fold(text);
    final found = query.isEmpty
        ? null
        : [
            for (final s in all)
              // Only some have other words.
              if ([name(s), if (context.strings.has('symptom.alias.${s.name}')) context.t('symptom.alias.${s.name}')].any((w) => _fold(w).contains(query))) s,
          ];
    final own = [
      for (final s in model.ownList)
        if (found == null || _fold(s).contains(query)) s,
    ];

    return FormColumn(
      children: [
        LcField(label: context.t('sym.search'), value: text, maxLength: Limits.name, onChanged: (v) => _text.value = v),
        if (found != null) ...[
          if (found.isNotEmpty)
            Multi<SymptomId>(
              label: context.t('log.symptoms'),
              value: model.symptoms.where(found.contains).toList(),
              onChanged: pick(found),
              options: options(found),
            ),
          if (found.isEmpty && own.isEmpty) ...[
            Semantics(liveRegion: true, child: Text(context.t('sym.none'))),
            LcButton(
              context.t('sym.add', {'text': text.trim()}),
              wide: true,
              onTap: model.ownList.length >= 20
                  ? null
                  : () {
                      model.addOwn(text.trim());
                      _text.value = '';
                    },
            ),
          ],
        ] else ...[
          if (model.symptoms.isNotEmpty)
            Multi<SymptomId>(label: context.t('sym.chosen'), value: model.symptoms, onChanged: model.setSymptoms, options: options(model.symptoms)),
          for (final MapEntry(key: group, value: list) in _groups.entries) _group(context, group, list.where(all.contains).toList(), options, pick),
        ],
        if (own.isNotEmpty)
          Multi<String>(label: context.t('symGroup.own'), value: model.custom, onChanged: model.setCustom, options: [for (final s in own) (s, s)]),
        LcButton(context.t('action.done'), kind: ButtonKind.primary, wide: true, onTap: () => Navigator.pop(context)),
      ],
    );
  }

  Widget _group(
    BuildContext context,
    String group,
    List<SymptomId> list,
    List<(SymptomId, Object)> Function(Iterable<SymptomId>) options,
    void Function(List<SymptomId>) Function(List<SymptomId>) pick,
  ) {
    final chosen = widget.model.symptoms.where(list.contains).toList();
    final title = context.t('symGroup.$group');
    return Details(
      key: ValueKey(group),
      summary: chosen.isEmpty ? title : context.t('sym.count', {'name': title, 'n': chosen.length}),
      children: [
        Multi<SymptomId>(label: title, value: chosen, onChanged: pick(list), options: options(list)),
        if (group == 'heat') Text(context.t('peri.line.heart'), style: context.type.small),
        if (group == 'urine') Text(context.t('body.discharge'), style: context.type.small),
      ],
    );
  }
}
