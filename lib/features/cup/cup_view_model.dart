library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/products.dart';

/// Put in, take out, clean, boil, store.
const cupSteps = [
  ('cup.step.in', ['cup.step.in.1', 'cup.step.in.2']),
  ('cup.step.out', ['cup.step.out.1']),
  ('cup.step.clean', ['cup.step.clean.1']),
  ('cup.step.boil', ['cup.step.boil.1']),
  ('cup.step.store', ['cup.step.store.1']),
];

class CupState extends Equatable {
  const CupState({required this.plain, required this.offerUse, required this.askAge, this.step = 0});

  /// The page about every product, in place of the cup guide.
  final bool plain;

  /// "I use a cup now" is shown.
  final bool offerUse;

  /// No birth year: the way to the full guide is "What I use".
  final bool askAge;

  /// The step on screen, from 0.
  final int step;

  CupState at(int step) => CupState(plain: plain, offerUse: offerUse, askAge: askAge, step: step);

  @override
  List<Object?> get props => [plain, offerUse, askAge, step];
}

CupState _read(AppSession s) {
  final profile = s.profile;
  return CupState(
    plain: cupMode(profile, s.today) == CupMode.neutral,
    offerUse: profile.stage != Stage.pregnant && !(profile.products?.using.contains(ProductId.cup) ?? false),
    askAge: profile.birthYear == null && profile.stage != Stage.firstPeriods,
  );
}

class CupViewModel extends SessionViewModel<CupState> {
  CupViewModel(SessionCubit session) : super(session, _read);

  @override
  void onSession(AppSession session) => emit(_read(session).at(state.step));

  void back() {
    if (state.step > 0) emit(state.at(state.step - 1));
  }

  void next() {
    if (state.step < cupSteps.length - 1) emit(state.at(state.step + 1));
  }

  /// Adds the cup to what she uses.
  List<Op> use() {
    final profile = session.profile;
    final old = profile.products;
    final using = [...?old?.using, ProductId.cup];
    final products = old?.copyWith(using: using) ?? Products(using: using);
    return [Put(profile.copyWith(products: () => products))];
  }
}
