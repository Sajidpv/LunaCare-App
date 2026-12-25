/// The "Changes" card of the years around the last period: counts only.
/// Port of src/components/mode/Changes.tsx.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/changes.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../shared/names.dart';
import 'bars.dart';

const _lines = ['peri.line.heavier', 'peri.line.heart', 'peri.line.hrt', 'peri.line.options', 'peri.pregnancy'];

class Changes extends StatefulWidget {
  const Changes({super.key});

  @override
  State<Changes> createState() => _ChangesState();
}

class _ChangesState extends LocalState<Changes> {
  late final _all = local(false);

  @override
  Widget view(BuildContext context) {
    final AppSession(:data, :profile, :today) = context.session;
    final lang = context.lang;
    final facts = periChanges(data, profile, today);
    final all = _all.value;
    List<({String label, int value, String text})> rows(List<DatedValue> list) => [
      for (final x in list) (label: formatDate(x.date, lang, DateStyle.dayMon), value: x.value, text: context.t('peri.days', {'n': x.value})),
    ];
    return TestId(
      'changes',
      key: const Key('changes'),
      child: Section(
        panel: true,
        title: context.t('peri.changes'),
        children: [
          if (facts.gaps.isEmpty && facts.bleed.isEmpty && facts.symptoms.isEmpty) Muted(context.t('peri.nothing')),
          if (facts.gaps.isNotEmpty) ...bars(context, context.t('peri.gaps'), rows(facts.gaps)),
          if (facts.bleed.isNotEmpty) ...bars(context, context.t('peri.bleed'), rows(facts.bleed)),
          for (final s in all ? facts.symptoms : facts.symptoms.take(8))
            ...bars(context, context.t('peri.month', {'name': symptomName(context, s.id)}), [
              for (final r in s.rows) (label: formatDate('${r.date}-01', lang, DateStyle.mon), value: r.value, text: context.t('peri.days', {'n': r.value})),
            ], key: ValueKey(s.id)),
          if (facts.symptoms.length > 8)
            Links(
              children: [LcButton(context.t(all ? 'action.showLess' : 'action.showAll'), kind: ButtonKind.plain, onTap: () => _all.value = !all)],
            ),
          if (facts.sleep != null) Text(context.t('peri.sleep', {'n': facts.sleep!})),
          for (final key in _lines) Text(context.t(key)),
        ],
      ),
    );
  }
}
