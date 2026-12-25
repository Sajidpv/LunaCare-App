/// The page for the doctor as a list of blocks. The preview and the printed HTML are both
/// drawn from it, so they cannot differ. Port of the article in src/app/doctor/page.tsx and
/// of src/components/CareSummary.tsx.
library;

import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/care_summary.dart';
import '../../domain/models.dart';
import '../shared/names.dart';
import 'doctor_view_model.dart';

sealed class DocBlock {
  const DocBlock();
}

class DocTitle extends DocBlock {
  const DocTitle(this.text);
  final String text;
}

class DocHeading extends DocBlock {
  const DocHeading(this.text);
  final String text;
}

class DocText extends DocBlock {
  const DocText(this.text, {this.small = false});
  final String text;
  final bool small;
}

/// The first cell of each row is its header.
class DocTable extends DocBlock {
  const DocTable(this.head, this.rows);
  final List<String> head;
  final List<List<String>> rows;
}

class DocList extends DocBlock {
  const DocList(this.items, {this.visits});
  final List<String> items;

  /// The visits these items are, so that the preview can offer to leave one out.
  final List<({String id, String date})>? visits;
}

/// "Show all" under the symptoms: on the screen only.
class DocMore extends DocBlock {
  const DocMore();
}

/// [s] gives the words of the language she picked, never the discreet ones: a doctor needs
/// plain medical words.
List<DocBlock> summaryDocument(DoctorState state, Translate s) {
  final DoctorState(:choices, :profile, :today, :facts, :care) = state;
  final lang = choices.lang;
  String date(ISODate d) => formatDate(d, lang, DateStyle.dayMonYear);
  String symptom(String id) => SymptomId.values.any((x) => x.name == id) ? s('symptom.$id') : id;
  String times(Iterable<String> list) => list.map((x) => formatTime(x, lang)).join(', ');
  String number(num x) => '${x is double && x == x.truncateToDouble() ? x.toInt() : x}';
  final out = <DocBlock>[];
  void heading(String text) => out.add(DocHeading(text));
  void text(String words) => out.add(DocText(words));
  void values(String title, Iterable<(ISODate, String)> rows) {
    if (rows.isEmpty) return;
    heading(s(title));
    text([for (final (d, v) in rows) '${date(d)}: $v'].join('; '));
  }

  void list(String title, List<String> rows) {
    if (rows.isEmpty) return;
    heading(s(title));
    out.add(DocList(rows));
  }

  out.add(DocTitle(s('doc.title')));
  if (choices.withName) text(s('doc.name', {'name': profile.name}));
  text(s('doc.made', {'date': date(today)}));
  text(facts.lastStart != null ? s('doc.lastPeriod', {'date': date(facts.lastStart!)}) : s('doc.noPeriods'));
  if (facts.rows.isNotEmpty) {
    heading(s('doc.cycles', {'n': facts.rows.length}));
    out.add(
      DocTable(
        [
          for (final k in const ['doc.colStart', 'doc.colLength', 'doc.colBleed', 'doc.colFlow', 'doc.colPain']) s(k),
        ],
        [
          for (final r in facts.rows)
            [
              date(r.start),
              '${r.length ?? '–'}',
              '${r.bleeding ?? '–'}',
              r.flow == null ? '–' : s('flow.${r.flow!.name}'),
              r.pain == null ? '–' : s('pain.${r.pain}'),
            ],
        ],
      ),
    );
    if (facts.range case final range?) text(s('doc.range', {'min': range.min, 'max': range.max}));
  }
  if (facts.symptoms.isNotEmpty) {
    heading(s('doc.symptoms'));
    text(
      [
        for (final x in choices.allSymptoms ? facts.symptoms : facts.symptoms.take(8)) s('doc.symptomDays', {'name': symptom(x.symptom), 'n': x.days}),
      ].join('; '),
    );
    if (facts.symptoms.length > 8) out.add(const DocMore());
  }
  list('doc.medicines', [
    for (final m in facts.medicines) [m.name, m.dose ?? '', times(m.times), ...medicineDetail(m, s, lang)].where((x) => x.isNotEmpty).join(', '),
  ]);
  values('doc.temp', [for (final x in facts.temps) (x.date, '${number(x.value)} °C')]);
  if (facts.basal) text('${s('body.basal')}. ${s('body.caution')}');
  if (facts.mucus.isNotEmpty) {
    heading(s('body.mucus'));
    text(s('body.caution'));
    text([for (final r in facts.mucus) '${date(r.date)}: ${s('mucus.${r.value.name}')}'].join('; '));
  }
  values('prod.docAmountTitle', [for (final r in facts.cupTotals) (r.date, '${r.value} mL')]);
  if (facts.peri case final peri?) {
    heading(s('peri.changes'));
    if (peri.lastBleed case final last?) text(s('peri.lastBleed', {'date': date(last)}));
    for (final (key, rows) in [('peri.gaps', peri.gaps), ('peri.bleed', peri.bleed)]) {
      if (rows.isNotEmpty) text('${s(key)}: ${[for (final r in rows) '${date(r.date)}: ${r.value}'].join('; ')}');
    }
    for (final x in peri.symptoms.take(8)) {
      final months = [for (final r in x.rows) '${formatDate('${r.date}-01', lang, DateStyle.mon)} ${r.value}'].join(', ');
      text('${s('peri.month', {'name': symptom(x.id)})}: $months');
    }
    if (peri.sleep case final sleep?) text(s('peri.sleep', {'n': number(sleep)}));
  }
  values('doc.weight', [for (final x in facts.weights) (x.date, number(x.value))]);
  values('doc.notes', [for (final x in facts.notes) (x.date, x.value)]);
  values('doc.intimacy', [
    for (final x in facts.intimacy)
      (
        x.date,
        [
          if (x.value.intimacy case final i?) s('intimacy.${i.name}'),
          if (x.value.broke ?? false) s('sex.broke'),
          if (x.value.ec case final ec?) '${s('ec.taken')} (${s('ec.${ec.name}')})',
        ].join(', '),
      ),
  ]);
  if (facts.contra case final contra? when contra.uses.isNotEmpty) {
    list('doc.incContra', [
      for (final u in contra.uses)
        [
          s('doc.contraUse', {'name': s('contra.m.${u.method.name}'), 'from': date(u.start)}),
          if (u.end case final end?) s('doc.contraEnd', {'to': date(end)}),
        ].join(' '),
    ]);
    values('contra.effects', [
      for (final x in contra.effects) (x.date, [for (final e in x.value) s('effect.${e.name}')].join(', ')),
    ]);
  }
  list('doc.flags', [for (final f in facts.flags) s('flag.${f.id.name}')]);
  if (facts.listed case final listed?) {
    heading(s('doc.list'));
    text(s('doc.exercise', {'n': listed.exercise}));
    for (final m in listed.medicines) {
      text(s('doc.medTimes', {'name': m.name, 'n': m.times.length, 'times': times((m.times.toSet().toList()..sort()).take(8))}));
    }
  }
  if (facts.signs case final signs?) {
    heading(s('signs.title'));
    text(s('signs.condition'));
    final cycle = signs.facts;
    out.add(
      DocList([
        if (!signs.teen && !cycle.hormonal) ...[
          s('signs.cycleCount', {'n': cycle.cycles}),
          if (cycle.longest case final longest?) ...[
            s('signs.longest', {'n': longest}),
            s('signs.under21', {'n': cycle.under21}),
            s('signs.over35', {'n': cycle.over35}),
          ],
        ],
        if (!signs.teen && cycle.hormonal) s('signs.hormonal'),
        if (cycle.sinceLast case final days?) s('signs.sinceLast', {'n': days}),
        for (final x in signs.levels)
          s('doc.sign', {
            'name': s('signs.${wireOf(x.sign)}'),
            'latest': s('signs.level${x.latest}'),
            'highest': s('signs.level${x.highest}'),
            'month': x.first == null ? '–' : formatDate(x.first!, lang, DateStyle.monthYear),
          }),
        if (signs.sleep case final sleep?) s('doc.sleep', {'n': number(sleep)}),
        if (signs.movement case final movement?) s('doc.movement', {'n': number(movement)}),
        if (signs.told case final told? when choices.told) s('doc.told', {'answer': s(told == Told.skip ? 'signs.toldSkip' : 'action.${told.name}')}),
      ]),
    );
    values('doc.weight', [for (final x in signs.weight) (x.date, number(x.value))]);
    values('doc.waist', [for (final x in signs.waist) (x.date, number(x.value))]);
    heading(s('doc.questions'));
    out.add(
      DocList([
        for (final q in questionsOf(choices, s))
          if (q.trim().isNotEmpty) q,
      ]),
    );
  }
  _care(out, care, lang, s, date);
  out.add(DocText(s('doc.footer'), small: true));
  return out;
}

List<String> questionsOf(DoctorChoices choices, Translate s) => choices.questions ?? [s('doc.q1'), s('doc.q2'), s('doc.q3')];

void _care(List<DocBlock> out, CareSummary care, Lang lang, Translate s, String Function(ISODate d) date) {
  void list(String title, List<String> rows) {
    if (rows.isEmpty) return;
    out.add(DocHeading(s(title)));
    out.add(DocList(rows));
  }

  String joined(List<String?> parts) => [
    for (final p in parts)
      if (p != null && p.isNotEmpty) p,
  ].join(', ');

  if (care.visits case final visits?) {
    out.add(DocHeading(s('care.sumVisits')));
    out.add(
      DocList(
        [
          for (final v in visits.list) joined([date(v.date), v.place, v.reason, v.said]),
        ],
        visits: [for (final v in visits.list) (id: v.id, date: v.date)],
      ),
    );
    list('care.sumTests', visits.tests);
    if (visits.next case final next?) out.add(DocText(s('care.nextValue', {'date': date(next)})));
    list('care.sumAsks', visits.asks);
  }
  if (care.preg case final preg?) {
    final progress = preg.progress;
    out.add(DocHeading(s('care.sumPreg')));
    out.add(
      DocText(
        '${s('care.sumWeek', {'week': progress.week, 'day': progress.day, 'date': date(progress.dueDate)})} '
        '${s(preg.basis == PregnancyBasis.lmp ? 'care.sumLmp' : 'care.sumDue')}',
      ),
    );
    list('care.sumChecks', [for (final p in preg.checks) '${date(p.start)}: ${p.title}']);
    list('care.sumBleed', [
      for (final l in preg.bleeding)
        s('care.sumBleedRow', {
          'date': date(l.date),
          'flow': l.flow == null ? '–' : s('flow.${l.flow!.name}'),
          'pain': l.pain == null ? '–' : s('pain.${l.pain}'),
        }),
    ]);
    if (preg.moves.isNotEmpty) {
      list('care.sumMoves', [
        for (final m in preg.moves) '${date(m.date)}, ${s('care.sumMoveRow', {'time': formatTime(m.time, lang), 'min': m.minutes, 'n': m.taps})}',
      ]);
      out.add(DocText(s('care.sumMovesNote')));
    }
  }
  list('care.sumAsha', [
    for (final a in care.asha) joined([date(a.date), s('care.type.${a.type.name}'), a.told, a.advised]),
  ]);
}
