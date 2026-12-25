/// Waking temperatures and mucus notes as written. No cover line, ovulation mark, smoothing
/// or remark on a rise (SPEC-EXTRA §4). Port of src/components/mode/Basal.tsx.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/daily.dart';
import '../../domain/models.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import 'charts.dart';

const _days = 40;

typedef BasalDay = ({ISODate date, num? temp, Mucus? mucus, bool period});

/// The last [_days] days, oldest first, with what she asked to see on them.
List<BasalDay> basalDays(AppSession s) {
  final AppSession(:data, :prefs, :profile, :today) = s;
  return List.generate(_days, (i) {
    final date = addDays(today, i + 1 - _days);
    final log = s.logs.where((l) => l.date == date).firstOrNull;
    final c = (profile.bodyNotes?.basal ?? false) && (log?.basal ?? false) ? log!.tempC : null;
    return (
      date: date,
      temp: c == null
          ? null
          : prefs.tempUnit == TempUnit.f
          ? ((c * 9 / 5 + 32) * 100 + 0.5).floor() / 100
          : c,
      mucus: (profile.bodyNotes?.mucus ?? false) ? log?.mucus : null,
      period: isPeriodDay(data, profile, date, today),
    );
  });
}

class Basal extends StatelessWidget {
  const Basal({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final c = context.colors;
    final lang = context.lang;
    final days = basalDays(session);
    final noted = [
      for (final d in days)
        if (d.temp != null || d.mucus != null) d,
    ];
    if (noted.isEmpty) return const SizedBox.shrink();
    final temps = [for (final d in days) ?d.temp];
    String short(ISODate d) => formatDate(d, lang, DateStyle.dayMon);
    String mucus(Mucus m) => context.t('mucus.${wireOf(m)}');
    String value(BasalDay d) => [
      if (d.temp case final temp?) '${temp.toStringAsFixed(2)} °${wireOf(session.prefs.tempUnit)}',
      if (d.mucus case final m?) mucus(m),
      if (d.period) context.t('body.periodDay'),
    ].join(', ');
    final slime = [
      for (final d in noted)
        if (d.mucus != null) d,
    ];
    final small = context.type.small;

    return TestId(
      'basal',
      key: const Key('basal'),
      child: Section(
        panel: true,
        title: context.t('body.chart'),
        children: [
          Text(context.t('body.caution'), style: context.type.strong),
          if (temps.isNotEmpty)
            ColumnsChart(
              label: context.t('body.chart'),
              painter: (drawn) => _BasalPainter(days: days, temps: temps, fill: c.primary, shade: c.periodSoft, ink: c.ink, ground: c.control, drawn: drawn),
            ),
          ChartEnds(short(days.first.date), short(session.today)),
          if (slime.isNotEmpty)
            Text([for (final d in slime.skip(slime.length > 8 ? slime.length - 8 : 0)) '${short(d.date)}: ${mucus(d.mucus!)}'].join(' · '), style: small),
          TableDetails(rows: [for (final d in noted) (short(d.date), value(d))]),
          Text(context.t('body.how'), style: small),
          Text(context.t('body.discharge'), style: small),
        ],
      ),
    );
  }
}

class _BasalPainter extends CustomPainter {
  const _BasalPainter({
    required this.days,
    required this.temps,
    required this.fill,
    required this.shade,
    required this.ink,
    required this.ground,
    required this.drawn,
  });
  final List<BasalDay> days;
  final List<num> temps;
  final Color fill;
  final Color shade;
  final Color ink;
  final Color ground;
  final double drawn;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / (_days * 10), sy = size.height / 100;
    final low = temps.reduce((a, b) => b < a ? b : a) - 0.2;
    final high = temps.reduce((a, b) => b > a ? b : a) + 0.2;
    double y(num v) => 95 - (v - low) / (high - low) * 90;
    for (final (i, d) in days.indexed) {
      if (d.period) canvas.drawRect(Rect.fromLTWH(i * 10 * sx, 0, 10 * sx, size.height), Paint()..color = shade);
    }
    canvas.clipRect(Rect.fromLTWH(0, -8, size.width * drawn, size.height + 16));
    for (final (i, d) in days.indexed) {
      final temp = d.temp;
      if (temp == null) continue;
      final next = i + 1 < days.length ? days[i + 1].temp : null;
      // Gaps are left open: only neighbouring days are joined.
      if (next != null) dashed(canvas, Offset((i * 10 + 5) * sx, y(temp) * sy), Offset((i * 10 + 15) * sx, y(next) * sy), ink);
      canvas.drawRRect(RRect.fromRectXY(Rect.fromLTWH((i * 10 + 2) * sx, (y(temp) - 2) * sy, 6 * sx, 4 * sy), 2 * sx, 2 * sy), Paint()..color = fill);
    }
  }

  @override
  bool shouldRepaint(_BasalPainter old) => old.days != days || old.fill != fill || old.shade != shade || old.ink != ink || old.drawn != drawn;
}
