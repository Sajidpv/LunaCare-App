/// The counts and averages behind the charts: the reading part of src/components/Insights.tsx.
/// Numbers only; the view says them.
library;

import 'package:equatable/equatable.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/sort.dart';
import '../../domain/bodysigns.dart';
import '../../domain/cycle/pregnancy.dart';
import '../../domain/insights.dart';
import '../../domain/models.dart';

typedef CycleDay = ({int day, num? value, int count});

class InsightsState extends Equatable {
  const InsightsState({
    required this.pregnant,
    required this.week,
    required this.noted,
    required this.cycle,
    required this.period,
    required this.pain,
    required this.flow,
    required this.moods,
    required this.symptoms,
    required this.energies,
    required this.nights,
    required this.habits,
    required this.signs,
    required this.minutes,
  });

  final bool pregnant;

  /// The week of the pregnancy, when the dates make sense.
  final int? week;

  /// Days of the last 30 with a log or a tick.
  final int noted;
  final List<Length> cycle;
  final List<Length> period;
  final List<CycleDay> pain;
  final List<CycleDay> flow;
  final List<Count> moods;
  final List<Count> symptoms;
  final List<Count> energies;
  final List<({ISODate date, num? value})> nights;
  final List<({ISODate date, int taken, int skipped, int list})> habits;

  /// Weeks each body sign was noted in, most first. Null: body signs are not shown to her.
  final List<({SignId sign, int weeks})>? signs;

  /// Movement minutes of each week.
  final List<({ISODate start, int? minutes})> minutes;

  @override
  List<Object?> get props => [pregnant, week, noted, cycle, period, pain, flow, moods, symptoms, energies, nights, habits, signs, minutes];
}

InsightsState _read(AppSession s) {
  final AppSession(:data, :profile, :today) = s;
  final pregnant = profile.stage == Stage.pregnant;
  final sizes = lengths(data, profile);

  final content = visibleContent(profile, today);
  final shown = content.mode == BodyMode.adult || content.mode == BodyMode.teen ? content.signs : null;
  final weeks = shown == null ? const <BodyWeek>[] : summary(data, profile.id, today);

  final progress = pregnant && profile.pregnancy != null ? pregnancyProgress(profile.pregnancy!, today) : null;
  final since = addDays(today, -29);
  bool recent(String date) => date.compareTo(since) >= 0 && date.compareTo(today) <= 0;

  return InsightsState(
    pregnant: pregnant,
    week: progress != null && progress.valid ? progress.week : null,
    noted: {
      for (final l in s.logs)
        if (recent(l.date)) l.date,
      for (final x in data.ticks)
        if (x.profileId == profile.id && recent(x.date)) x.date,
    }.length,
    cycle: sizes.cycle,
    period: sizes.period,
    pain: byCycleDay(data, profile, today, CycleRead.pain),
    flow: byCycleDay(data, profile, today, CycleRead.flow),
    moods: frequency(data, profile, today, FrequencyRead.moods),
    symptoms: frequency(data, profile, today, FrequencyRead.symptoms),
    energies: energy(data, profile, today),
    nights: sleep(data, profile, today),
    habits: habits(data, profile, today),
    signs: shown == null
        ? null
        : stableSorted([
            for (final sign in shown) (sign: sign, weeks: weeks.where((w) => (w.checkIn?.signs[sign] ?? 0) > 0).length),
          ], (a, b) => b.weeks - a.weeks),
    minutes: [for (final w in weeks) (start: w.start, minutes: w.movement)],
  );
}

class InsightsViewModel extends SessionViewModel<InsightsState> {
  InsightsViewModel(SessionCubit session) : super(session, _read);
}
