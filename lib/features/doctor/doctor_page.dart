/// The summary she takes to a doctor: her own records, in the language she picks.
/// Port of src/app/doctor/page.tsx.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation.dart';
import '../../app/page.dart';
import '../../app/routes.dart';
import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import 'doctor_view_model.dart';
import 'summary_document.dart';
import 'summary_html.dart';

class DoctorPage extends StatelessWidget {
  const DoctorPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => DoctorViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<DoctorViewModel, DoctorState>(
      builder: (context, state) {
        // The switches are in the app's language, the page in the one she picks.
        final words = Strings.of(state.choices.lang);
        final blocks = summaryDocument(state, words.t);
        return LcPage(
          title: context.t('doc.title'),
          parent: Routes.cycles,
          children: [
            // A Section here, so that the page leaves no extra gap under its bar.
            Section(
              title: context.t('doc.options'),
              children: [_Options(state: state, words: words.t, onPrint: () => Device.instance.printHtml(summaryHtml(blocks, state.choices.lang)))],
            ),
            _Preview(blocks: blocks, lang: state.choices.lang),
          ],
        );
      },
    ),
  );
}

class _Options extends StatelessWidget {
  const _Options({required this.state, required this.words, required this.onPrint});
  final DoctorState state;
  final Translate words;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<DoctorViewModel>();
    final DoctorState(:choices, :offers) = state;
    final options = choices.options;
    final care = choices.care;
    Widget toggle(String key, bool value, ValueChanged<bool> onChanged) => LcSwitch(label: context.t(key), value: value, onChanged: onChanged);
    final questions = questionsOf(choices, words);

    return FormColumn(
      gap: Space.s3,
      children: [
        Choice<Lang>(
          label: context.t('doc.language'),
          value: choices.lang,
          onChanged: (lang) async {
            if (lang == null) return;
            await Strings.load(lang);
            if (!vm.isClosed) vm.setLang(lang);
          },
          options: const [(Lang.en, 'English'), (Lang.ml, 'മലയാളം')],
        ),
        toggle('doc.incName', choices.withName, (on) => vm.change((c) => c.copyWith(withName: on))),
        toggle(offers.noWeight ? 'doc.temp' : 'doc.incMeasures', options.measures, (on) => vm.setOptions(options.copyWith(measures: on))),
        toggle('doc.incNotes', options.notes, (on) => vm.setOptions(options.copyWith(notes: on))),
        if (offers.intimacy) toggle('doc.incIntimacy', options.intimacy, (on) => vm.setOptions(options.copyWith(intimacy: on))),
        if (offers.contra) toggle('doc.incContra', options.contra, (on) => vm.setOptions(options.copyWith(contra: on))),
        toggle('doc.incList', options.list, (on) => vm.setOptions(options.copyWith(list: on))),
        if (offers.pill) toggle('pack.doc', options.pill, (on) => vm.setOptions(options.copyWith(pill: on))),
        if (offers.peri) toggle('peri.doc', options.peri, (on) => vm.setOptions(options.copyWith(peri: on))),
        if (offers.cup) toggle('prod.docAmount', options.cup, (on) => vm.setOptions(options.copyWith(cup: on))),
        if (offers.signs) toggle('doc.incSigns', options.signs, (on) => vm.setOptions(options.copyWith(signs: on))),
        toggle('care.sumVisits', care.visits, (on) => vm.setCare(care.copyWith(visits: on, hidden: const []))),
        if (offers.preg) toggle('care.sumPreg', care.preg, (on) => vm.setCare(care.copyWith(preg: on))),
        if (offers.preg && care.preg) toggle('care.sumMoves', care.moves, (on) => vm.setCare(care.copyWith(moves: on))),
        if (offers.asha) toggle('care.sumAsha', care.asha, (on) => vm.setCare(care.copyWith(asha: on))),
        Links(
          children: [LcButton(context.t('nav.visits'), kind: ButtonKind.plain, href: Routes.visits, onTap: () => context.open(Routes.visits))],
        ),
        if (offers.signs && options.signs) ...[
          toggle('doc.incTold', choices.told, (on) => vm.change((c) => c.copyWith(told: on))),
          if (offers.signWeight) toggle('doc.incSignWeight', options.signWeight, (on) => vm.setOptions(options.copyWith(signWeight: on))),
          if (offers.signWaist) toggle('doc.incSignWaist', options.signWaist, (on) => vm.setOptions(options.copyWith(signWaist: on))),
          for (final (i, q) in questions.indexed)
            LcField(
              key: ValueKey(i),
              label: context.t('doc.question', {'n': i + 1}),
              value: q,
              maxLength: 200,
              onChanged: (text) => vm.change((c) => c.copyWith(questions: () => [for (final (j, x) in questions.indexed) j == i ? text : x])),
            ),
        ],
        LcButton(context.t('doc.print'), kind: ButtonKind.primary, wide: true, onTap: onPrint),
      ],
    );
  }
}

/// The page as it will be printed, in the app's colours.
class _Preview extends StatelessWidget {
  const _Preview({required this.blocks, required this.lang});
  final List<DocBlock> blocks;
  final Lang lang;

  @override
  Widget build(BuildContext context) {
    // Sizes of the picked language, as `:lang(ml)` does.
    final type = LcType(ml: lang == Lang.ml, full: context.type.full);
    final line = BorderSide(color: context.colors.line);
    Widget cell(String text, FontWeight weight) => Padding(
      padding: const EdgeInsets.fromLTRB(0, Space.s2, Space.s2, Space.s2),
      child: Text(
        text,
        style: TextStyle(fontSize: 14, fontWeight: weight, fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );
    TableRow row(List<String> cells, FontWeight weight) => TableRow(
      decoration: BoxDecoration(border: Border(bottom: line)),
      children: [for (final text in cells) cell(text, weight)],
    );

    Widget draw(DocBlock block) => switch (block) {
      DocTitle(:final text) => Heading(text, style: type.title),
      DocHeading(:final text) => Heading(text, style: type.heading),
      DocText(:final text, :final small) => Text(text, style: small ? type.small : null),
      DocTable(:final head, :final rows) => Table(children: [row(head, FontWeight.w600), for (final r in rows) row(r, const FontWeight(450))]),
      DocList(:final items, :final visits) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, item) in items.indexed)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ExcludeSemantics(child: SizedBox(width: 20, child: Text('•'))),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item),
                      if (visits != null)
                        LcButton(
                          context.t('care.sumRemove', {'date': _day(visits[i].date)}),
                          kind: ButtonKind.plain,
                          onTap: () => context.read<DoctorViewModel>().hideVisit(visits[i].id),
                        ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      DocMore() => const _More(),
    };

    return TestId(
      'summary',
      key: const Key('summary'),
      child: Section(children: [for (final block in blocks) draw(block)]),
    );
  }

  String _day(String date) => formatDate(date, lang, DateStyle.dayMonYear);
}

class _More extends StatelessWidget {
  const _More();

  @override
  Widget build(BuildContext context) {
    final all = context.watch<DoctorViewModel>().state.choices.allSymptoms;
    return Links(
      children: [
        LcButton(
          context.t(all ? 'action.showLess' : 'action.showAll'),
          kind: ButtonKind.plain,
          onTap: () => context.read<DoctorViewModel>().change((c) => c.copyWith(allSymptoms: !all)),
        ),
      ],
    );
  }
}
