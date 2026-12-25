/// Port of src/components/CheckInSheet.tsx: one sheet with flow, pain, mood, energy and today's
/// list. Opened from the card on Today, and from the + of the navigation.
library;

import 'dart:async';

import 'package:flutter/widgets.dart' hide Flow;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/checkin.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/layout.dart';
import '../../ui/local_state.dart';
import '../../ui/sheet.dart';
import '../../ui/tokens.dart';
import '../shared/day_log.dart';
import '../shared/faces.dart';
import '../shared/log_sheet.dart';
import 'cards/body_signs.dart';
import 'cards/peri_today.dart';
import 'cards/today_list.dart';

/// The same sheet, opened from the bar at the bottom. Its title and X are already around it
/// (lib/app/sheets.dart).
class QuickSheetBody extends StatelessWidget {
  const QuickSheetBody({super.key});

  @override
  Widget build(BuildContext context) => CheckInBody(
    onMore: () {
      // "More" takes the place of the check-in: the day's form, on its own.
      final root = Navigator.of(context, rootNavigator: true).context;
      final today = root.read<SessionCubit>().session!.today;
      Navigator.pop(context);
      unawaited(showLogSheet(root, today));
    },
  );
}

/// [auto]: it opened by itself. [first]: for the first time, so it can be turned off here.
class CheckInBody extends StatefulWidget {
  const CheckInBody({super.key, required this.onMore, this.auto = false, this.first = false});
  final VoidCallback onMore;
  final bool auto;
  final bool first;

  @override
  State<CheckInBody> createState() => _CheckInBodyState();
}

class _CheckInBodyState extends LocalState<CheckInBody> {
  /// Her data as it was when the sheet opened.
  late final AppData _before;

  @override
  void initState() {
    super.initState();
    _before = context.fresh;
  }

  void _write(DayLog Function(DayLog log) change) => unawaited(saveDayLog(context, context.read<SessionCubit>().session!.today, change));

  @override
  Widget view(BuildContext context) {
    final AppSession(:data, :profile, :today) = context.session;
    final log = data.logs.where((l) => l.profileId == profile.id && l.date == today).firstOrNull;
    // Said here because the toast is behind the sheet.
    final saved = !identical(data.logs, _before.logs) || !identical(data.ticks, _before.ticks);
    final (total: total, left: left, started: _) = checkIn(data, profile, today);
    final state = left > 0 ? context.t('checkin.left', {'left': left, 'total': total}) : context.t('checkin.done');

    return FormColumn(
      children: [
        Semantics(liveRegion: true, child: Muted(saved ? '$state ${context.t('checkin.saved')}' : state)),
        if (profile.stage == Stage.pregnant) Panel(alert: true, children: [Text(context.t('preg.warning'))]),
        Choice<Flow>(
          label: context.t('log.flow'),
          clearable: true,
          value: log?.flow,
          onChanged: (v) => _write((l) => l.copyWith(flow: () => v)),
          options: [for (final f in Flow.values) (f, context.t('flow.${f.name}'))],
        ),
        Choice<int>(
          label: context.t('log.pain'),
          clearable: true,
          value: log?.pain,
          onChanged: (v) => _write((l) => l.copyWith(pain: () => v)),
          options: painOptions(context),
        ),
        Multi<MoodId>(
          label: context.t('log.mood'),
          value: log?.moods ?? const [],
          onChanged: (v) => _write((l) => l.copyWith(moods: v)),
          options: moodOptions(context),
        ),
        Choice<int>(
          label: context.t('log.energy'),
          clearable: true,
          value: log?.energy,
          onChanged: (v) => _write((l) => l.copyWith(energy: () => v)),
          options: energyOptions(context),
        ),
        if ((profile.peri?.on ?? false) && profile.stage == Stage.cycling) const PeriToday(chipsOnly: true),
        if (profile.bodySigns?.enabled ?? false) const BodyChips(),
        LcButton(context.t('today.more'), onTap: widget.onMore),
        // A section's own 32 above comes on top of the sheet's gap, as in the web app.
        if (!(profile.daily?.hidden ?? false)) const TodayList(index: null),
        Padding(
          padding: EdgeInsets.only(top: (profile.daily?.hidden ?? false) ? 0 : Space.s1),
          child: ActionRow(
            children: [
              LcButton(
                context.t(widget.auto ? 'checkin.notNow' : 'action.done'),
                kind: widget.auto ? ButtonKind.outline : ButtonKind.primary,
                onTap: () => Navigator.pop(context),
              ),
              if (widget.auto && widget.first)
                LcButton(
                  context.t('checkin.never'),
                  kind: ButtonKind.plain,
                  onTap: () {
                    unawaited(context.store.setPrefs((p) => p.copyWith(checkInAuto: () => false)));
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}
