/// Port of src/app/weeks/moves/page.tsx. A note of what she felt, never a test.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../data/store.dart';
import '../../domain/limits.dart';
import '../../domain/pregnancy/movements.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import 'common.dart';
import 'moves_view_model.dart';

/// `.section.stack`: the stack's 8 and the section's 12 between children.
const double _gap = Space.s2 + Space.s3;

class MovesPage extends StatelessWidget {
  const MovesPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => MovesViewModel(context.read<SessionCubit>(), context.read<LunaStore>()),
    child: BlocBuilder<MovesViewModel, MovesState>(
      builder: (context, state) => PregPage(title: context.t('pg.moves'), children: _children(context, state)),
    ),
  );

  List<Widget> _children(BuildContext context, MovesState state) {
    final vm = context.read<MovesViewModel>();
    Widget stack(List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: Space.s8),
      child: FormColumn(gap: _gap, children: children),
    );
    if (state.stage == MovementStage.early) {
      return [
        Section(children: [Text(context.t('pg.movesEarly'))]),
      ];
    }
    if (state.step == MovesStep.contact) {
      return [
        TestId(
          'contact-now',
          key: const Key('contact-now'),
          child: Semantics(
            container: true,
            liveRegion: true,
            child: stack([
              Text(context.t('pg.contactNow'), style: context.type.statement),
              Text(context.t('pg.contactBody')),
              const CallButtons(),
              LcButton(context.t('pg.back'), wide: true, onTap: vm.home),
            ]),
          ),
        ),
      ];
    }
    final counting = state.stage == MovementStage.counting;
    final count = state.count;
    return [
      stack([
        if (state.stage == MovementStage.unknown) Text(context.t('pg.movesNoDates')),
        _RedEdge(context.t('pg.less'), onTap: vm.contact),
        if (counting && state.step == MovesStep.home) LcButton(context.t('pg.startCount'), kind: ButtonKind.primary, wide: true, onTap: vm.ask),
        if (counting && state.step == MovesStep.ask) ...[
          Heading(context.t('pg.usual')),
          ActionRow(
            children: [
              LcButton(context.t('pg.yes'), onTap: () => vm.answer(Usual.yes)),
              LcButton(context.t('pg.no'), onTap: () => vm.answer(Usual.no)),
              LcButton(context.t('pg.unsure'), onTap: () => vm.answer(Usual.unsure)),
            ],
          ),
        ],
        if (counting && state.step == MovesStep.counter && count != null) ...[
          Text(context.t('pg.countLine'), style: context.type.strong),
          LcButton(context.t('pg.felt'), kind: ButtonKind.primary, wide: true, minHeight: 96, textStyle: const TextStyle(fontSize: 20), onTap: vm.felt),
          Semantics(
            liveRegion: true,
            child: Text('${context.t('pg.taps', {'n': count.taps})}. ${context.t('pg.started', {'time': formatTime(count.time, context.lang)})}'),
          ),
          ActionRow(
            children: [
              LcButton(context.t('pg.undo'), onTap: count.taps == 0 ? null : vm.undo),
              LcButton(context.t('pg.finish'), onTap: vm.finish),
            ],
          ),
        ],
        if (state.step == MovesStep.saved) ...[
          Semantics(liveRegion: true, child: Text(context.t('pg.saved'), style: context.type.strong)),
          LcField(label: context.t('pg.note'), value: state.note, maxLength: Limits.tickNote, onChanged: vm.typeNote),
          LcButton(context.t('pg.saveNote'), wide: true, onTap: vm.saveNote),
        ],
      ]),
      Section(children: [Text(context.t('pg.learn'))]),
      if (state.history.isNotEmpty)
        Section(
          title: context.t('pg.history'),
          children: [
            LcList(
              children: [
                for (final m in state.history)
                  LcRow(
                    key: ValueKey(m.id),
                    title: formatDate(m.date, context.lang),
                    sub: [
                      context.t('pg.historyRow', {'time': formatTime(m.time, context.lang), 'min': m.minutes, 'n': m.taps}),
                      ?m.note,
                    ].join('\n'),
                  ),
              ],
            ),
          ],
        ),
    ];
  }
}

/// A button with the thick red edge (`.redEdge`).
class _RedEdge extends StatelessWidget {
  const _RedEdge(this.text, {required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: Space.tap),
      padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: context.colors.period, width: 3),
        borderRadius: const BorderRadius.all(Radii.pill),
      ),
      child: Text(text, textAlign: TextAlign.center, style: context.type.strong),
    ),
  );
}
