/// Port of src/app/food/page.tsx.
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/bodysigns.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/tokens.dart';
import '../shared/guide.dart';
import 'food_view_model.dart';
import 'plate.dart';

const _parts = [
  ('food.vegetables', 'food.vegetablesVeg', 'food.same'),
  ('food.protein', 'food.proteinVeg', 'food.proteinAlso'),
  ('food.grain', 'food.grainVeg', 'food.same'),
  ('food.fruit', 'food.fruitVeg', 'food.same'),
];

class FoodPage extends StatelessWidget {
  const FoodPage({super.key});

  @override
  Widget build(BuildContext context) => Guide(
    title: 'food.title',
    content: (mode) => mode == BodyMode.adult
        ? const [_Adult()]
        : [
            Panel(children: [Text(context.t('food.teen'))]),
            Text(context.t('food.teenMore')),
          ],
  );
}

class _Adult extends StatelessWidget {
  const _Adult();

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => FoodViewModel(context.read<SessionCubit>()),
    child: BlocBuilder<FoodViewModel, FoodState>(
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Panel(warn: true, children: [Text(context.t('food.intro'))]),
          LcSwitch(label: context.t('food.hide'), value: state.hidden, onChanged: (v) => context.save(context.read<FoodViewModel>().hide(v))),
          if (state.hidden)
            Muted(context.t('food.hidden'))
          else ...[
            Text(context.t('signs.noBest')),
            Section(index: 0, title: context.t('food.plateTitle'), children: [const Plate(), Text(context.t('food.plate')), Text(context.t('food.portions'))]),
            Section(
              index: 1,
              children: [
                for (final (title, veg, also) in _parts)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Heading(context.t(title)),
                      _Foods([(context.t('food.colVeg'), context.t(veg)), (context.t('food.colAlso'), context.t(also))]),
                    ],
                  ),
              ],
            ),
            Section(
              index: 2,
              title: context.t('food.ideas'),
              children: [
                // 16 between a meal's name, its list and the next meal.
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.s4,
                    children: [
                      for (final (title, options) in state.meals) ...[
                        Heading(context.t(title)),
                        Bullets([for (final key in options) Text(context.t(key))]),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            Section(
              title: context.t('food.habits'),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s1),
                  child: Bullets([for (var n = 1; n <= 5; n++) Text(context.t('food.h$n'))]),
                ),
                Text(context.t('food.festival')),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

/// `.table` with a heading at the start of each row.
class _Foods extends StatelessWidget {
  const _Foods(this.rows);
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    Widget cell(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(0, Space.s2, Space.s2, Space.s2),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight(450), fontFeatures: [FontFeature.tabularFigures()]),
      ),
    );
    final line = BoxDecoration(
      border: Border(bottom: BorderSide(color: context.colors.line)),
    );
    return Table(
      children: [
        for (final (head, value) in rows) TableRow(decoration: line, children: [cell(head), cell(value)]),
      ],
    );
  }
}
