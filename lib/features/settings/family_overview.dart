/// One person's next estimate or status, for the profile switcher. Port of src/components/OverviewLine.tsx.
library;

import 'package:flutter/widgets.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/cycle/estimate.dart';
import '../../domain/cycle/status.dart';
import '../../domain/family.dart';
import '../../domain/first_period.dart';
import '../../domain/health.dart';
import '../../domain/models.dart';
import '../../domain/next_text.dart';
import '../../ui/paths.dart';
import '../../ui/tokens.dart';
import '../shared/outlook_text.dart';
import '../today/cards/health_card.dart' show healthIcons;

class OverviewLine extends StatelessWidget {
  const OverviewLine({super.key, required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final AppSession(:data, :today) = context.session;
    final (text, could) = _words(context, data, today);
    // The level only; the reasons are on that person's own Today.
    final level = health(data, profile, today).level;
    final sub = context.type.sub.copyWith(color: context.colors.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // No test id on these: a node of their own would be left out of the row's name.
        Text(text, key: const Key('overview'), style: sub),
        if (could != null) Text(could, style: sub),
        Text.rich(
          TextSpan(
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: ExcludeSemantics(child: LcIcon(healthIcons[level]!, size: 16, stroke: 1.75, color: context.colors.muted)),
              ),
              TextSpan(text: ' ${context.t('health.${level.name}')}'),
            ],
          ),
          style: sub,
          key: const Key('overview-health'),
        ),
      ],
    );
  }

  /// The line, and for a coming period a second one with its range.
  (String, String?) _words(BuildContext context, AppData data, ISODate today) {
    if (awaitingFirst(data, profile)) return (outlookText(context, outlook(profile, today)), null);
    final periods = data.periods.where((p) => p.profileId == profile.id).toList();
    Map<String, Object> words(ForecastWindow w) => nextWords((center: w.center, from: w.from, to: w.to), context.lang);
    String line(String key, [Map<String, Object> values = const {}]) => context.t(key, values);
    return switch (status(periods, profile, today)) {
      PregnantStatus(:final progress) => (
        progress != null && progress.valid
            ? '${line('status.pregnant', {'week': progress.week, 'day': progress.day})}. ${line('preg.due', {'date': formatDate(progress.dueDate, context.lang)})}'
            : line('stage.pregnant'),
        null,
      ),
      UpcomingStatus(:final window) => (
        line('next.around', words(window)),
        '${line('next.could', words(window))} ${line('next.lasts', {'n': estimate(periods, profile).p})}',
      ),
      DueStatus(:final window) => (line('family.due', words(window)), null),
      BleedingStatus(:final day) => (line('status.bleeding', {'day': day}), null),
      ConfirmEndStatus() => (line('family.confirmEnd'), null),
      LapsedStatus(:final days) => (line('family.lapsed', {'days': days}), null),
      LateStatus(:final days) => (days == 1 ? line('status.lateOne') : line('status.late', {'days': days}), null),
      NoPeriodsStatus() || BreakStatus() || NoDatesStatus() => (line('family.noDates'), null),
    };
  }
}
