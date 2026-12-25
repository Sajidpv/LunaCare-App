/// Before the first period: a rough window of months, getting ready, and when to see a doctor.
/// Port of src/components/FirstPeriod.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../core/ids.dart';
import '../../../domain/first_period.dart';
import '../../../domain/models.dart';
import '../../../domain/ops.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/local_state.dart';
import '../../../ui/sheet.dart';
import '../../../ui/tokens.dart';
import '../../shared/outlook_text.dart';
import '../../shared/period_save.dart';
import '../../shared/period_sheet.dart';
import '../../shared/profile_fields.dart';
import '../../shared/safety.dart';

class FirstPeriodCard extends StatelessWidget {
  const FirstPeriodCard({super.key});

  @override
  Widget build(BuildContext context) {
    final AppSession(:profile, :today) = context.session;
    final o = outlook(profile, today);
    final ready = profile.puberty?.ready ?? const <ReadyId>[];

    void setReady(ReadyId id, bool on) {
      final next = on ? [...ready, id] : [...ready.where((x) => x != id)];
      unawaited(context.save([Put(profile.copyWith(puberty: () => (profile.puberty ?? const Puberty()).copyWith(ready: () => next)))]));
    }

    void started() {
      final message = context.t('today.started', {'date': formatDate(today, context.lang)});
      unawaited(savePeriod(context, Period(id: newId(), profileId: profile.id, start: today), message));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: Space.s4, bottom: Space.s2),
          child: Semantics(header: true, headingLevel: 1, child: _Balanced(outlookText(context, o), style: context.type.title)),
        ),
        Semantics(
          container: true,
          explicitChildNodes: true,
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s2,
            children: [
              if (o.confidence != OutlookConfidence.none) Text(context.t('first.confidence.${o.confidence.name}'), style: context.type.strong),
              if (o.confidence == OutlookConfidence.none) Muted(context.t(o.basis == Basis.age ? 'first.whyAge' : 'first.whyUnknown')),
              if (o.reasons.isNotEmpty) Muted([for (final r in o.reasons) context.t('first.why.${r.name}')].join(' ')),
            ],
          ),
        ),
        const Safety(),
        if (o.doctor.isNotEmpty)
          TestId(
            'first-doctor',
            key: const Key('first-doctor'),
            child: Panel(warn: true, children: [Heading(context.t('flag.mention')), for (final d in o.doctor) Text(context.t('first.see.${d.name}'))]),
          ),
        Padding(
          padding: const EdgeInsets.only(top: Space.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            // The stack's 8 and the section's 12 both apply.
            spacing: Space.s2 + Space.s3,
            children: [
              LcButton(context.t('first.started'), kind: ButtonKind.primary, wide: true, onTap: started),
              LcButton(context.t('today.otherDay'), kind: ButtonKind.plain, onTap: () => showPeriodSheet(context)),
              LcButton(context.t('first.signs'), wide: true, onTap: () => _showSignsSheet(context)),
            ],
          ),
        ),
        Section(
          title: context.t('first.ready'),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final id in ReadyId.values)
                  LcSwitch(
                    label: context.t('first.ready.${id.name}'),
                    hint: context.t('first.ready.${id.name}How'),
                    value: ready.contains(id),
                    onChanged: (on) => setReady(id, on),
                  ),
              ],
            ),
          ],
        ),
        Section(
          panel: true,
          title: context.t('first.parents'),
          children: [
            Points([context.t('first.parentTalk'), context.t('first.parentPrivacy'), context.t('first.parentDoctor')]),
          ],
        ),
      ],
    );
  }
}

/// `text-wrap: balance` for the statement: the narrowest width that keeps the same number of lines.
class _Balanced extends StatelessWidget {
  const _Balanced(this.text, {required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      );
      int lines(double width) => (painter..layout(maxWidth: width)).computeLineMetrics().length;
      final wanted = lines(box.maxWidth);
      var low = 0.0, high = box.maxWidth;
      if (wanted > 1) {
        // A word wider than the box must not be broken to balance the rest.
        low = painter.minIntrinsicWidth.clamp(0, high);
        while (high - low > 1) {
          final mid = (low + high) / 2;
          lines(mid) > wanted ? low = mid : high = mid;
        }
      }
      painter.dispose();
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox(
          width: high,
          child: Text(text, style: style),
        ),
      );
    },
  );
}

Future<void> _showSignsSheet(BuildContext context) => showLcSheet<void>(context, title: context.t('first.signs'), body: (_) => const _SignsForm());

/// A month and a year; it counts only when both are chosen and not in the future.
class _MonthField extends StatefulWidget {
  const _MonthField({required this.label, this.value, required this.today, required this.from, required this.onChanged});
  final String label;

  /// 'YYYY-MM'.
  final String? value;
  final ISODate today;
  final int from;
  final ValueChanged<String?> onChanged;

  @override
  State<_MonthField> createState() => _MonthFieldState();
}

class _MonthFieldState extends LocalState<_MonthField> {
  late final _month = local<int?>(widget.value == null ? null : int.parse(widget.value!.substring(5)));
  late final _year = local<int?>(widget.value == null ? null : int.parse(widget.value!.substring(0, 4)));

  void _set(int? month, int? year) {
    _month.value = month;
    _year.value = year;
    final ym = month == null || year == null ? null : '$year-${month.toString().padLeft(2, '0')}';
    widget.onChanged(ym != null && ym.compareTo(widget.today.substring(0, 7)) <= 0 ? ym : null);
  }

  @override
  Widget view(BuildContext context) {
    final skip = context.t('family.skip');
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(child: Text(widget.label, style: context.type.label)),
          const SizedBox(height: Space.s1),
          Pair(
            LcSelect<int?>(
              label: context.t('first.month'),
              value: _month.value,
              options: monthOptions(context.lang, skip),
              onChanged: (m) => _set(m, _year.value),
            ),
            LcSelect<int?>(
              label: context.t('first.year'),
              value: _year.value,
              options: yearOptions(widget.from, int.parse(widget.today.substring(0, 4)), skip),
              onChanged: (y) => _set(_month.value, y),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignsForm extends StatefulWidget {
  const _SignsForm();

  @override
  State<_SignsForm> createState() => _SignsFormState();
}

class _SignsFormState extends LocalState<_SignsForm> {
  // As she opened it: what is typed here is not overwritten by a change elsewhere.
  late final AppSession _opened = context.session;
  late final _signs = local(_opened.profile.puberty ?? const Puberty());
  late final _birthMonth = local(_opened.profile.birthMonth);
  late final _birthYear = local(_opened.profile.birthYear);

  void _submit() {
    final profile = context.read<SessionCubit>().session!.profile;
    final s = _signs.value;
    // An untouched "no" is left out, as a month not chosen is.
    final puberty = s.copyWith(hair: () => s.hair == true ? true : null, spurt: () => s.spurt == true ? true : null);
    final next = withWho(profile.copyWith(puberty: () => puberty), (
      relation: profile.relation,
      birthMonth: _birthMonth.value,
      birthYear: _birthYear.value,
      birthDay: profile.birthDay,
    ));
    unawaited(context.run([Put(next)], context.t('today.noted')));
    Navigator.pop(context);
  }

  @override
  Widget view(BuildContext context) {
    final today = context.session.today;
    final year = int.parse(today.substring(0, 4));
    final skip = context.t('family.skip');
    final s = _signs.value;
    return FormColumn(
      children: [
        Muted(context.t('first.allOptional')),
        Pair(
          LcSelect<int?>(
            label: context.t('family.birthMonth'),
            value: _birthMonth.value,
            options: monthOptions(context.lang, skip),
            onChanged: (v) => _birthMonth.value = v,
          ),
          LcSelect<int?>(
            label: context.t('family.birthYear'),
            value: _birthYear.value,
            options: yearOptions(year - 25, year, skip),
            onChanged: (v) => _birthYear.value = v,
          ),
        ),
        _MonthField(
          label: context.t('first.breast'),
          value: s.breast,
          today: today,
          from: year - 10,
          onChanged: (v) => _signs.value = _signs.value.copyWith(breast: () => v),
        ),
        _MonthField(
          label: context.t('first.discharge'),
          value: s.discharge,
          today: today,
          from: year - 5,
          onChanged: (v) => _signs.value = _signs.value.copyWith(discharge: () => v),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LcSwitch(
              label: context.t('first.hair'),
              value: s.hair ?? false,
              onChanged: (v) => _signs.value = s.copyWith(hair: () => v),
            ),
            LcSwitch(
              label: context.t('first.spurt'),
              value: s.spurt ?? false,
              onChanged: (v) => _signs.value = s.copyWith(spurt: () => v),
            ),
          ],
        ),
        LcSelect<int?>(
          label: context.t('first.motherAge'),
          value: s.motherAge,
          options: [(null, skip), for (var age = 8; age <= 18; age++) (age, '$age')],
          onChanged: (v) => _signs.value = _signs.value.copyWith(motherAge: () => v),
        ),
        ActionRow(
          children: [
            LcButton(context.t('action.close'), onTap: () => Navigator.pop(context)),
            LcButton(context.t('action.save'), kind: ButtonKind.primary, onTap: _submit),
          ],
        ),
      ],
    );
  }
}
