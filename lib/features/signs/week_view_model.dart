/// The weekly check-in: what she has chosen for one week, not saved yet.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/ids.dart';
import '../../domain/bodysigns.dart';
import '../../domain/daily.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';

class WeekForm extends Equatable {
  const WeekForm({
    required this.week,
    this.signs = const {},
    this.sleepy,
    this.meals = const [],
    this.otherMin,
    this.strength,
    this.weight = '',
    this.waist = '',
    this.badWeight = false,
    this.badWaist = false,
  });
  final ISODate week;
  final Map<SignId, int> signs;
  final int? sleepy;
  final List<MealHabit> meals;
  final int? otherMin;
  final int? strength;
  final String weight;
  final String waist;
  final bool badWeight;
  final bool badWaist;

  WeekForm copyWith({
    Map<SignId, int>? signs,
    int? Function()? sleepy,
    List<MealHabit>? meals,
    int? Function()? otherMin,
    int? Function()? strength,
    String? weight,
    String? waist,
    bool? badWeight,
    bool? badWaist,
  }) => WeekForm(
    week: week,
    signs: signs ?? this.signs,
    sleepy: sleepy == null ? this.sleepy : sleepy(),
    meals: meals ?? this.meals,
    otherMin: otherMin == null ? this.otherMin : otherMin(),
    strength: strength == null ? this.strength : strength(),
    weight: weight ?? this.weight,
    waist: waist ?? this.waist,
    badWeight: badWeight ?? this.badWeight,
    badWaist: badWaist ?? this.badWaist,
  );

  @override
  List<Object?> get props => [week, signs, sleepy, meals, otherMin, strength, weight, waist, badWeight, badWaist];
}

String _shown(num? x) => x == null ? '' : '${x == x.truncateToDouble() ? x.toInt() : x}';

class WeekViewModel extends Cubit<WeekForm> {
  WeekViewModel(this._session) : super(_read(_session.session!, weekStartOf(_session.session!.today)));

  final SessionCubit _session;

  static CheckIn? _saved(AppSession s, ISODate week) => s.data.checkins.where((c) => c.profileId == s.profile.id && c.weekStart == week).firstOrNull;

  /// Weight has one home: the day log. This week writes today; an earlier week writes its Sunday.
  static ISODate _weightDate(AppSession s, ISODate week) => week == weekStartOf(s.today) ? s.today : addDays(week, 6);

  static DayLog? _dayLog(AppSession s, ISODate week) {
    final date = _weightDate(s, week);
    return s.logs.where((l) => l.date == date).firstOrNull;
  }

  static WeekForm _read(AppSession s, ISODate week) {
    final saved = _saved(s, week);
    return WeekForm(
      week: week,
      signs: saved?.signs ?? const {},
      sleepy: saved?.sleepy,
      meals: saved?.meals ?? const [],
      otherMin: saved?.otherMin,
      strength: saved?.strengthDays,
      weight: _shown(_dayLog(s, week)?.weightKg),
      waist: _shown(saved?.waistCm),
    );
  }

  /// This week and the eleven before it, newest first.
  List<ISODate> get weeks {
    final start = weekStartOf(_session.session!.today);
    return [for (var i = 0; i < summaryWeeks; i++) addDays(start, -7 * i)];
  }

  /// Another week shows that week's answers.
  void setWeek(ISODate week) => emit(_read(_session.session!, week));

  void change(WeekForm next) => emit(next);

  void setSign(SignId sign, int? level) {
    final next = {...state.signs};
    if (level == null) {
      next.remove(sign);
    } else {
      next[sign] = level;
    }
    emit(state.copyWith(signs: next));
  }

  /// What saving writes. Null if a number is out of range, which the form then says.
  List<Op>? submit() {
    final s = _session.session!;
    final content = visibleContent(s.profile, s.today);
    final form = state;
    var badWeight = false, badWaist = false;
    num? read(String value, (num, num) range, void Function() bad) {
      if (value.trim().isEmpty) return null;
      final n = double.tryParse(value.trim());
      if (n == null || !n.isFinite || n < range.$1 || n > range.$2) {
        bad();
        return null;
      }
      return n == n.truncateToDouble() ? n.toInt() : n;
    }

    final kg = content.weight ? read(form.weight, Limits.weightKg, () => badWeight = true) : null;
    final cm = content.waist ? read(form.waist, Limits.waistCm, () => badWaist = true) : null;
    emit(form.copyWith(badWeight: badWeight, badWaist: badWaist));
    if (badWeight || badWaist) return null;

    // Answers to questions that are not shown now are kept.
    final base = _saved(s, form.week) ?? CheckIn(id: newId(), profileId: s.profile.id, weekStart: form.week);
    final next = base.copyWith(
      signs: form.signs,
      meals: form.meals,
      sleepy: () => form.sleepy,
      otherMin: () => form.otherMin,
      strengthDays: () => form.strength,
      waistCm: content.waist ? () => cm : null,
    );
    final log = _dayLog(s, form.week);
    return [
      Put(next),
      if (content.weight && kg != log?.weightKg) Put((log ?? emptyLog(newId(), s.profile.id, _weightDate(s, form.week))).copyWith(weightKg: () => kg)),
    ];
  }

  int get listedMinutes {
    final s = _session.session!;
    return tickMinutes(s.data, s.profile.id, state.week);
  }
}
