/// "Family check": one event, and what each person may need for it. Hidden in discreet mode.
/// Port of src/components/FamilyCheck.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../core/sort.dart';
import '../../domain/cycle/clash.dart';
import '../../domain/family.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/next_text.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../shared/outlook_text.dart';
import '../shared/safety.dart';
import '../shared/share_sheet.dart';

/// What is said about one person.
List<String> _rowText(BuildContext context, FamilyRow row) {
  switch (row) {
    case PregnantRow():
      return [context.t('family.noPeriod')];
    case FirstRow(:final outlook, :final carry):
      return [outlookText(context, outlook), if (carry) context.t('family.carry')];
    case ClashRow(:final clash, :final pack):
      final Clash(:result, :range) = clash;
      if (result == ClashResult.invalid) return const [];
      return [
        context.t('clash.${result.name}'),
        if (range != null)
          if (range.center case final center?)
            context.t('clash.range', nextWords((center: center, from: range.from, to: range.to), context.lang))
          else
            formatRange(range.from, range.to, context.lang),
        if (pack != null) context.t('family.pack.${pack.name}'),
      ];
  }
}

class FamilyCheck extends StatelessWidget {
  const FamilyCheck({super.key});

  @override
  Widget build(BuildContext context) {
    final AppSession(:data, :prefs, :today) = context.session;
    if (prefs.discreet || data.profiles.length < 2) return const SizedBox.shrink();
    final events = stableSorted(data.plans.where((p) => (p.family ?? false) && p.end.compareTo(today) >= 0), (a, b) => a.start.compareTo(b.start));
    return Section(
      title: context.t('family.check'),
      children: [
        Muted(context.t('family.intro')),
        if (events.isNotEmpty)
          LcList(
            children: [for (final p in events) _EventRow(p, data: data, today: today, key: ValueKey(p.id))],
          ),
        if (events.isNotEmpty) Safety(text: context.t('estimate.safety')),
        Links(children: [LcButton(context.t('family.add'), onTap: () => _showEventSheet(context))]),
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow(this.event, {super.key, required this.data, required this.today});
  final Plan event;
  final AppData data;
  final ISODate today;

  @override
  Widget build(BuildContext context) {
    final need = [
      for (final r in familyCheck(data, (start: event.start, end: event.end), today))
        if ((r is ClashRow && r.pack != null) || (r is FirstRow && r.carry)) r.profile.name,
    ];
    return Pressable(
      onTap: () => _showEventSheet(context, event: event),
      shrink: false,
      radius: Radii.cell,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.tap),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TitleSub(title: event.title, sub: formatRange(event.start, event.end, context.lang)),
              Text(
                need.isEmpty ? context.t('family.needsNone') : context.t('family.needs', {'names': need.join(', ')}),
                // `strong.small`: the small class wins over the bold, and the line keeps the body's height.
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight(450)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showEventSheet(BuildContext context, {Plan? event}) => showLcSheet<void>(
  context,
  title: context.t('family.check'),
  body: (_) => _EventForm(event: event),
);

class _EventForm extends StatefulWidget {
  const _EventForm({this.event});
  final Plan? event;

  @override
  State<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends LocalState<_EventForm> {
  late final _title = local(widget.event?.title ?? '');
  late final _start = local<String>(widget.event?.start ?? '');
  late final _end = local<String>(widget.event?.end ?? '');

  @override
  Widget view(BuildContext context) {
    final AppSession(:data, :profile, :today) = context.session;
    final event = widget.event;
    final title = _title.value, start = _start.value;
    final max = '${int.parse(today.substring(0, 4)) + 5}-12-31';
    final to = _end.value.isEmpty ? start : _end.value;
    final ordered = start.isNotEmpty && to.compareTo(start) >= 0 && to.compareTo(today) >= 0 && to.compareTo(max) <= 0;
    final rows = ordered ? familyCheck(data, (start: start, end: to), today) : const <FamilyRow>[];

    void save() {
      final value = Plan(
        id: event?.id ?? newId(),
        profileId: event?.profileId ?? profile.id,
        title: title.trim(),
        start: start,
        end: to,
        kind: PlanKind.plan,
        family: true,
      );
      unawaited(context.run([Put(value)], context.t('today.noted')));
      Navigator.pop(context);
    }

    void delete() {
      unawaited(context.run([Remove(Kind.plans, event!.id)], context.t('daily.removed')));
      Navigator.pop(context);
    }

    // Over this one: closing the preview comes back to the results, as in the web app.
    void share() {
      final text = [
        '${title.trim().isEmpty ? context.t('family.check') : title.trim()}, ${formatRange(start, to, context.lang)}',
        for (final r in rows) '${r.profile.name}: ${_rowText(context, r).join('. ')}',
        context.t('estimate.safety'),
      ].join('\n');
      final note = context.t('family.shareNote');
      unawaited(showShareSheet(context, initial: text, note: note));
    }

    return FormColumn(
      children: [
        LcField(label: context.t('family.event'), value: title, maxLength: Limits.name, onChanged: (v) => _title.value = v),
        DateField(label: context.t('clash.from'), value: start, max: max, onChanged: (v) => _start.value = v),
        DateField(label: context.t('clash.to'), value: to, min: start.isEmpty ? '1950-01-01' : start, max: max, onChanged: (v) => _end.value = v),
        Semantics(
          container: true,
          explicitChildNodes: true,
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (start.isNotEmpty && !ordered) Text(context.t(to.compareTo(start) < 0 ? 'clash.order' : 'clash.past')),
              if (ordered) ...[
                TestId(
                  'family-results',
                  key: const Key('family-results'),
                  child: LcList(
                    children: [
                      for (final r in rows)
                        ConstrainedBox(
                          key: ValueKey(r.profile.id),
                          constraints: const BoxConstraints(minHeight: 56),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: Space.s1),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(r.profile.name, style: context.type.strong),
                                for (final line in _rowText(context, r)) Text(line, style: context.type.sub.copyWith(color: context.colors.muted)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Safety(text: context.t('estimate.safety')),
              ],
            ],
          ),
        ),
        ActionRow(
          children: [
            event != null ? LcButton(context.t('action.delete'), onTap: delete) : LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(context.t('family.share'), onTap: ordered ? share : null),
            LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: ordered && title.trim().isNotEmpty ? save : null),
          ],
        ),
      ],
    );
  }
}
