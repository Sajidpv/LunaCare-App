/// Form parts shared by the welcome steps, the profile sheet, Settings and Today: ports of
/// FamilyFields.tsx, WhenFields.tsx and Pregnancy.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';

/// Who a profile is for, and the optional birth day, month and year.
typedef Who = ({Relation? relation, int? birthYear, int? birthMonth, int? birthDay});

Who whoOf(Profile p) => (relation: p.relation, birthYear: p.birthYear, birthMonth: p.birthMonth, birthDay: p.birthDay);
Profile withWho(Profile p, Who who) =>
    p.copyWith(relation: () => who.relation, birthYear: () => who.birthYear, birthMonth: () => who.birthMonth, birthDay: () => who.birthDay);

List<(int?, String)> monthOptions(Lang lang, String empty) => [
  (null, empty),
  for (var m = 1; m <= 12; m++) (m, formatDate('2000-${m.toString().padLeft(2, '0')}-01', lang, DateStyle.month)),
];

/// Newest first.
List<(int?, String)> yearOptions(int from, int to, String empty) => [(null, empty), for (var y = to; y >= from; y--) (y, '$y')];

class FamilyFields extends StatelessWidget {
  const FamilyFields({super.key, required this.value, required this.today, required this.onChanged});
  final Who value;
  final ISODate today;
  final ValueChanged<Who> onChanged;

  @override
  Widget build(BuildContext context) {
    final v = value;
    final skip = context.t('family.skip');
    final year = int.parse(today.substring(0, 4));
    final day = LcSelect<int?>(
      label: context.t('family.birthDay'),
      value: v.birthDay,
      options: [(null, skip), for (var d = 1; d <= 31; d++) (d, '$d')],
      onChanged: (d) => onChanged((relation: v.relation, birthYear: v.birthYear, birthMonth: v.birthMonth, birthDay: d)),
    );
    final month = LcSelect<int?>(
      label: context.t('family.birthMonth'),
      value: v.birthMonth,
      options: monthOptions(context.lang, skip),
      onChanged: (m) => onChanged((relation: v.relation, birthYear: v.birthYear, birthMonth: m, birthDay: v.birthDay)),
    );
    final years = LcSelect<int?>(
      label: context.t('family.birthYear'),
      value: v.birthYear,
      options: yearOptions(year - 100, year, skip),
      onChanged: (y) => onChanged((relation: v.relation, birthYear: y, birthMonth: v.birthMonth, birthDay: v.birthDay)),
    );
    return FormColumn(
      children: [
        Choice(
          label: context.t('family.relation'),
          clearable: true,
          value: v.relation,
          options: [for (final r in Relation.values) (r, context.t('family.rel.${r.name}'))],
          onChanged: (r) => onChanged((relation: r, birthYear: v.birthYear, birthMonth: v.birthMonth, birthDay: v.birthDay)),
        ),
        Pair(day, month),
        Pair(years, const SizedBox()),
      ],
    );
  }
}

/// `.pair`: two fields side by side, level at the bottom.
class Pair extends StatelessWidget {
  const Pair(this.first, this.second, {super.key});
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: Space.s2,
    children: [
      Expanded(child: first),
      Expanded(child: second),
    ],
  );
}

({ISODate min, ISODate max}) pregnancyRange(PregnancyBasis basis, ISODate today) => switch (basis) {
  PregnancyBasis.lmp => (min: addDays(today, -301), max: today),
  PregnancyBasis.dueDate => (min: addDays(today, -21), max: addDays(today, 280)),
};

class PregnancyDates extends StatelessWidget {
  const PregnancyDates({super.key, required this.basis, required this.date, required this.today, required this.onChanged});
  final PregnancyBasis basis;

  /// '' when not given.
  final String date;
  final ISODate today;
  final void Function(PregnancyBasis basis, String date) onChanged;

  @override
  Widget build(BuildContext context) {
    final range = pregnancyRange(basis, today);
    String name(PregnancyBasis b) => context.t(b == PregnancyBasis.lmp ? 'preg.lmp' : 'preg.dueDate');
    return FormColumn(
      children: [
        Choice(
          label: context.t('preg.basis'),
          value: basis,
          options: [for (final b in PregnancyBasis.values) (b, name(b))],
          onChanged: (b) => onChanged(b!, ''),
        ),
        DateField(label: name(basis), value: date, min: range.min, max: range.max, onChanged: (d) => onChanged(basis, d)),
      ],
    );
  }
}

/// The one thing asked about her cycle before a profile is made: a date, or that she has none.
typedef When = ({String start, bool unknown, PregnancyBasis basis, String pregDate});

const When noWhen = (start: '', unknown: false, basis: PregnancyBasis.lmp, pregDate: '');

bool whenAnswered(Stage stage, When when, ISODate today) {
  if (when.unknown) return true;
  if (stage != Stage.pregnant) return when.start.isNotEmpty && when.start.compareTo(today) <= 0;
  final (:min, :max) = pregnancyRange(when.basis, today);
  return when.pregDate.compareTo(min) >= 0 && when.pregDate.compareTo(max) <= 0;
}

class WhenFields extends StatelessWidget {
  const WhenFields({super.key, required this.stage, required this.value, required this.today, this.error, required this.onChanged});
  final Stage stage;
  final When value;
  final ISODate today;
  final String? error;
  final ValueChanged<When> onChanged;

  @override
  Widget build(BuildContext context) => FormColumn(
    children: [
      if (stage == Stage.pregnant)
        PregnancyDates(
          basis: value.basis,
          date: value.pregDate,
          today: today,
          onChanged: (basis, date) => onChanged((start: value.start, unknown: false, basis: basis, pregDate: date)),
        )
      else
        DateField(
          label: context.t('welcome.lastStart'),
          value: value.start,
          max: today,
          error: error,
          onChanged: (d) => onChanged((start: d, unknown: false, basis: value.basis, pregDate: value.pregDate)),
        ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: LcChip(
          on: value.unknown,
          text: context.t(stage == Stage.firstPeriods ? 'ob.noPeriod' : 'welcome.dontRemember'),
          onTap: () => onChanged((start: '', unknown: !value.unknown, basis: value.basis, pregDate: '')),
        ),
      ),
    ],
  );
}
