library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../domain/ops.dart';

const _meals = [
  ('food.breakfast', ['food.b1', 'food.b2', 'food.b3']),
  ('food.lunch', ['food.l1', 'food.l2']),
  ('food.evening', ['food.e1', 'food.e2', 'food.e3', 'food.e4']),
  ('food.dinner', ['food.d1', 'food.d2', 'food.d3']),
];

class FoodState extends Equatable {
  const FoodState({required this.hidden, required this.week});

  /// She has put the food content away.
  final bool hidden;

  /// Counts weeks from Monday. The order of the ideas rotates by it, never by anything she
  /// has logged.
  final int week;

  /// Each meal with this week's order of its ideas.
  List<(String, List<String>)> get meals => [
    for (final (title, options) in _meals) (title, [for (var i = 0; i < options.length; i++) options[(week + i) % options.length]]),
  ];

  @override
  List<Object?> get props => [hidden, week];
}

class FoodViewModel extends SessionViewModel<FoodState> {
  FoodViewModel(SessionCubit session)
    : super(session, (s) => FoodState(hidden: s.profile.bodySigns?.hideFood ?? false, week: ((toDay(s.today) + 3) / 7).floor()));

  List<Op> hide(bool hideFood) {
    final profile = session.profile;
    final signs = profile.bodySigns;
    if (signs == null) return const [];
    return [Put(profile.copyWith(bodySigns: () => signs.copyWith(hideFood: hideFood)))];
  }
}
