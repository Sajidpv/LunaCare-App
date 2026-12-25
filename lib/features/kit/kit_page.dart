/// Port of src/app/kit/page.tsx: medicines, supplies and what was spent.
library;

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/context_actions.dart';
import '../../app/navigation.dart';
import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/daily.dart';
import '../../domain/kit.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/controls.dart';
import '../../ui/icons.g.dart';
import '../../ui/layout.dart';
import '../../ui/motion.dart';
import '../../ui/paths.dart';
import '../../ui/tokens.dart';
import '../shared/names.dart';
import '../shared/safety.dart';
import 'kit_products.dart';
import 'kit_view_model.dart';
import 'medicine_sheet.dart';
import 'pack.dart';

class KitPage extends StatelessWidget {
  const KitPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => KitViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<KitViewModel, KitState>(
      builder: (context, state) => LcPage(
        tab: true,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: Space.s4, bottom: Space.s2),
            child: Heading(context.t('kit.title'), style: context.type.title, level: 1),
          ),
          Links(
            children: [
              for (final (route, key) in const [(Routes.visits, 'nav.visits'), (Routes.contacts, 'nav.contacts')])
                LcButton(context.t(key), href: route, onTap: () => context.open(route)),
            ],
          ),
          TwoColumns(first: _medicines(context, state), second: _rest(context, state)),
        ],
      ),
    ),
  );

  List<Widget> _medicines(BuildContext context, KitState s) {
    final c = context.colors;
    final lang = context.lang;
    final vm = context.read<KitViewModel>();
    void run(List<Op> ops) => unawaited(context.run(ops, context.t('today.noted')));
    return [
      Section(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Heading(context.t('kit.doses')),
              if (s.hasPack) const PackNotices(top: Space.s3),
            ],
          ),
          if (s.doses.isEmpty)
            DefaultTextStyle.merge(
              style: TextStyle(color: c.muted),
              child: Row(
                spacing: Space.s3,
                children: [
                  if (!context.session.prefs.discreet) const Blossom(size: 36),
                  Expanded(child: Text(context.t('kit.noDoses'))),
                ],
              ),
            ),
          if (s.doses.isNotEmpty) LcList(children: [for (final d in s.doses) _dose(context, d, run)]),
          for (final item in s.asNeeded) LcButton(context.t('med.tookNow', {'name': item.name}), wide: true, onTap: () => run(vm.tookNowOps(item))),
        ],
      ),
      Section(
        title: context.t('kit.medicines'),
        children: [
          if (s.medicines.isNotEmpty)
            LcList(
              children: [for (final item in s.medicines) _Line(key: ValueKey(item.id), child: _item(context, item, lang))],
            ),
          Links(
            children: [LcButton(context.t('kit.addMedicine'), onTap: () => showItemSheet(context, kind: ItemKind.medicine))],
          ),
          Muted(context.t('rem.cannot')),
        ],
      ),
    ];
  }

  Widget _dose(BuildContext context, DoseRow d, void Function(List<Op> ops) run) {
    final lang = context.lang;
    final vm = context.read<KitViewModel>();
    final name = d.medicine.name;
    return _Line(
      key: ValueKey('${d.medicine.id} ${d.time}'),
      child: Row(
        spacing: Space.s3,
        children: [
          _Check(value: d.taken, label: context.t('daily.mark', {'name': name}), onTap: () => run(vm.toggleOps(d))),
          Expanded(
            child: TitleSub(
              title: name,
              sub: [
                formatTime(d.at ?? d.time, lang),
                if (d.medicine.food case final food?) context.t('med.${food.name}'),
                if (d.skipped) context.t('med.skipped') else if (d.taken) context.t('med.taken'),
              ].join(', '),
            ),
          ),
          if (!d.taken && !d.skipped)
            LcButton(context.t('med.skipBtn'), kind: ButtonKind.plain, label: context.t('med.skip', {'name': name}), onTap: () => run(vm.skipOps(d))),
        ],
      ),
    );
  }

  /// A medicine or supply: its name and what is known of it. A tap edits it.
  Widget _item(BuildContext context, KitItem item, Lang lang) {
    final medicine = item.kind == ItemKind.medicine;
    final sub = [
      if (medicine) item.dose ?? '',
      if (medicine) item.times.map((t) => formatTime(t, lang)).join(', '),
      if (medicine) ...medicineDetail(item, context.t, lang),
      if (item.stock case final n?) context.t('kit.stockLeft', {'n': n}),
    ].where((s) => s.isNotEmpty).join(', ');
    return Pressable(
      onTap: () => showItemSheet(context, item: item, kind: item.kind),
      shrink: false,
      radius: Radii.cell,
      child: Container(
        constraints: const BoxConstraints(minHeight: Space.tap),
        padding: const EdgeInsets.symmetric(vertical: Space.s3),
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.name),
            if (sub.isNotEmpty) Text(sub, style: context.type.sub.copyWith(color: context.colors.muted)),
            if (item.when == Schedule.pack) PackDay(item: item),
          ],
        ),
      ),
    );
  }

  List<Widget> _rest(BuildContext context, KitState s) {
    final lang = context.lang;
    final vm = context.read<KitViewModel>();
    String t(String key, [Params params = const {}]) => context.t(key, params);
    String month(String m) => formatDate('$m-01', lang, DateStyle.mon);
    final next = s.nextFrom;
    return [
      Section(
        title: t('kit.supplies'),
        children: [
          if (!s.pregnant) const KitProducts(),
          if (s.supplies.isNotEmpty)
            LcList(
              children: [
                for (final item in s.supplies)
                  _Line(
                    key: ValueKey(item.id),
                    child: Row(
                      spacing: Space.s3,
                      children: [
                        Expanded(child: _item(context, item, lang)),
                        LcButton.icon(
                          LcIcons.minus,
                          label: t('kit.less', {'name': item.name}),
                          onTap: (item.stock ?? 0) == 0 ? null : () => unawaited(context.run(vm.stockOps(item, -1), t('today.noted'))),
                        ),
                        LcButton.icon(
                          LcIcons.plus,
                          label: t('kit.more', {'name': item.name}),
                          onTap: () => unawaited(context.run(vm.stockOps(item, 1), t('today.noted'))),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          for (final item in s.low)
            Panel(
              warn: true,
              children: [
                Text('${item.name}. ${item.kind == ItemKind.supply && next != null ? t('kit.lowBefore', {'date': formatDate(next, lang)}) : t('kit.low')}'),
              ],
            ),
          if (next != null && s.low.isNotEmpty) const Safety(),
          Links(
            children: [LcButton(t('kit.addSupply'), onTap: () => showItemSheet(context, kind: ItemKind.supply))],
          ),
        ],
      ),
      Section(
        title: t('kit.spent'),
        children: [
          Text(formatRupees(s.totals.last.paise), style: context.type.title),
          if (s.hasPurchases)
            _Spent(
              label: '${t('kit.chart')}. ${s.totals.map((m) => '${month(m.month)} ${formatRupees(m.paise)}').join(', ')}',
              months: [for (final m in s.totals) (name: month(m.month), paise: m.paise)],
            ),
          Links(children: [LcButton(t('kit.addPurchase'), onTap: () => showPurchaseSheet(context))]),
          if (s.thisMonth.isNotEmpty) ...[
            Heading(t('kit.recent')),
            LcList(
              children: [
                for (final p in s.thisMonth)
                  LcRow(
                    key: ValueKey(p.id),
                    title: p.label,
                    sub: '${formatDate(p.date, lang)}, ${formatRupees(p.paise)}',
                    trailing: LcButton.icon(
                      LcIcons.x,
                      label: t('kit.deletePurchase', {'name': p.label}),
                      onTap: () => unawaited(context.run([Remove(Kind.purchases, p.id)], t('daily.removed'))),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    ];
  }
}

/// `li.row`: at least 56 high.
class _Line extends StatelessWidget {
  const _Line({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 56),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s1),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [child],
      ),
    ),
  );
}

/// `.check input`: a pill that fills and gets a tick, as on Today's list.
class _Check extends StatelessWidget {
  const _Check({required this.value, required this.label, required this.onTap});
  final bool value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      checked: value,
      label: label,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.quick),
        width: 56,
        height: Space.tap,
        decoration: BoxDecoration(
          color: value ? c.primary : c.primary.withValues(alpha: 0),
          border: Border.all(color: value ? c.primary : c.control),
          borderRadius: const BorderRadius.all(Radii.pill),
        ),
        child: value
            ? DrawIn(
                duration: Motion.quick,
                builder: (_, t) => CustomPaint(painter: _Tick(c.onPrimary, t)),
              )
            : null,
      ),
    );
  }
}

/// The CSS tick: the right and bottom edges of an 8 by 16 box, turned 45 degrees.
class _Tick extends CustomPainter {
  const _Tick(this.color, this.t);
  final Color color;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2 - 2)
      // An eighth of a turn.
      ..rotate(0.7853981633974483);
    final path = Path()
      ..moveTo(-4, 6.5)
      ..lineTo(2.5, 6.5)
      ..lineTo(2.5, -8);
    for (final m in path.computeMetrics()) {
      canvas.drawPath(
        m.extractPath(0, m.length * t),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_Tick old) => old.t != t || old.color != color;
}

/// The last six months as bars, the web app's 300 × 120 SVG.
class _Spent extends StatelessWidget {
  const _Spent({required this.label, required this.months});
  final String label;
  final List<({String name, int paise})> months;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: label,
    child: AspectRatio(
      aspectRatio: 300 / 120,
      child: RepaintBoundary(
        child: DrawIn(
          builder: (context, t) => CustomPaint(
            painter: _SpentPainter(
              months,
              fill: context.colors.primary,
              // 12 in the drawing's own units: it grows with the drawing, not the text.
              text: context.type.body.copyWith(color: context.colors.muted, fontSize: 12, height: 1),
              drawn: t,
            ),
          ),
        ),
      ),
    ),
  );
}

class _SpentPainter extends CustomPainter {
  const _SpentPainter(this.months, {required this.fill, required this.text, required this.drawn});
  final List<({String name, int paise})> months;
  final Color fill;
  final TextStyle text;
  final double drawn;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 300);
    final most = months.fold(1, (a, m) => m.paise > a ? m.paise : a);
    for (final (i, m) in months.indexed) {
      final h = m.paise / most * 90 * drawn;
      if (h > 0) {
        final r = h < 12 ? h / 2 : 6.0;
        canvas.drawRRect(RRect.fromRectXY(Rect.fromLTWH(i * 50 + 10, 100 - h, 30, h), 6, r), Paint()..color = fill);
      }
      final painter = TextPainter(
        text: TextSpan(text: m.name, style: text),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(i * 50 + 25 - painter.width / 2, 116 - painter.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(_SpentPainter old) => old.months != months || old.fill != fill || old.text != text || old.drawn != drawn;
}
