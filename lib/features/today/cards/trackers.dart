/// Today's small tracker cards, one tap each, then "Your trackers" to add or remove them.
/// Only the first two cards show until she asks for more.
/// Port of src/components/Trackers.tsx.
library;

import 'package:material_ui/material_ui.dart';

import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../domain/age.dart';
import '../../../domain/gates.dart';
import '../../../domain/models.dart';
import '../../../domain/ops.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/local_state.dart';
import '../../../ui/tokens.dart';
import '../../kit/change_sheet.dart';
import '../../shared/day_log.dart';
import '../../shared/log_sheet.dart';
import '../../shared/profile_fields.dart';
import 'tracker_sheet.dart';

class Trackers extends StatefulWidget {
  const Trackers({super.key});

  @override
  State<Trackers> createState() => _TrackersState();
}

class _TrackersState extends LocalState<Trackers> {
  late final _more = local(false);

  @override
  Widget view(BuildContext context) {
    final session = context.session;
    final profile = session.profile;
    final today = session.today;
    final notes = profile.bodyNotes;
    final cards = <(String, Widget)>[
      if (!session.prefs.discreet && profile.showIntimacy && profile.stage == Stage.cycling && !isMinor(profile, today)) ('sex', const _Sex()),
      if (profile.stage != Stage.pregnant && (profile.products?.using.isNotEmpty ?? false)) ('products', const _Change()),
      if (bodyGate(profile, today) && ((notes?.basal ?? false) || (notes?.mucus ?? false))) ('notes', const _Notes()),
    ];
    final askBirth = profile.birthYear == null && profile.dismissed['birth'] == null && session.periods.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (askBirth) _Birth(key: ValueKey('birth-${profile.id}')),
        for (final (id, card) in _more.value ? cards : cards.take(2)) Section(key: ValueKey('tracker-$id'), panel: true, children: [card]),
        if (cards.length > 2) LcButton(context.t(_more.value ? 'track.less' : 'track.more'), kind: ButtonKind.plain, onTap: () => _more.value = !_more.value),
        TestId(
          'trackers',
          key: const Key('trackers'),
          child: Section(
            panel: true,
            children: [
              _GrowRow(
                text: context.t('track.title'),
                button: LcButton(context.t('track.edit'), onTap: () => showTrackerSheet(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// `.headRow.wrapRow`: words and a button, the button under them when there is no room.
class _GrowRow extends StatelessWidget {
  const _GrowRow({required this.text, required this.button});
  final String text;
  final Widget button;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.s2,
      runSpacing: Space.s2,
      // `flex-basis: 10rem`: the words ask for this much, so a long button goes under them.
      children: [
        ConstrainedBox(constraints: const BoxConstraints(minWidth: 160), child: Text(text)),
        button,
      ],
    ),
  );
}

class _Sex extends StatelessWidget {
  const _Sex();

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final today = session.today;
    final chosen = session.logs.where((l) => l.date == today).firstOrNull?.intimacy;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: context.t('track.sexToday'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s2,
        children: [
          ExcludeSemantics(child: Text(context.t('track.sexToday'))),
          Links(
            children: [
              for (final id in Intimacy.values)
                LcChip(
                  on: chosen == id,
                  text: context.t('track.${wireOf(id)}'),
                  onTap: () => saveDayLog(context, today, (log) => log.copyWith(intimacy: () => chosen == id ? null : id)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Change extends StatelessWidget {
  const _Change();

  @override
  Widget build(BuildContext context) => Links(
    children: [for (final p in context.session.profile.products!.using) LcButton(context.t('prod.did.${wireOf(p)}'), onTap: () => recordChange(context, p))],
  );
}

class _Notes extends StatelessWidget {
  const _Notes();

  @override
  Widget build(BuildContext context) => _GrowRow(
    text: context.t('track.notes'),
    button: LcButton(context.t('track.notesAdd'), onTap: () => showLogSheet(context, context.session.today)),
  );
}

/// Asked of a profile made before the birth date was needed, until answered or put off.
class _Birth extends StatefulWidget {
  const _Birth({super.key});

  @override
  State<_Birth> createState() => _BirthState();
}

class _BirthState extends LocalState<_Birth> {
  late final _month = local<int?>(null);
  late final _year = local<int?>(null);

  @override
  Widget view(BuildContext context) {
    final session = context.session;
    final profile = session.profile;
    final thisYear = int.parse(session.today.substring(0, 4));
    final month = _month.value;
    final year = _year.value;
    return TestId(
      'ask-birth',
      key: const Key('ask-birth'),
      child: Section(
        panel: true,
        children: [
          Text(context.t('track.birth')),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: Space.s2,
            children: [
              Expanded(
                child: LcSelect<int?>(
                  label: context.t('track.birthMonth'),
                  value: month,
                  options: monthOptions(context.lang, '–'),
                  onChanged: (v) => _month.value = v,
                ),
              ),
              Expanded(
                child: LcSelect<int?>(
                  label: context.t('track.birthYear'),
                  value: year,
                  options: yearOptions(thisYear - 100, thisYear, '–'),
                  onChanged: (v) => _year.value = v,
                ),
              ),
            ],
          ),
          Links(
            children: [
              LcButton(
                context.t('action.save'),
                onTap: month == null || year == null ? null : () => context.save([Put(profile.copyWith(birthMonth: () => month, birthYear: () => year))]),
              ),
              LcButton(
                context.t('track.later'),
                kind: ButtonKind.plain,
                onTap: () => context.save([
                  Put(profile.copyWith(dismissed: {...profile.dismissed, 'birth': '1'})),
                ]),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
