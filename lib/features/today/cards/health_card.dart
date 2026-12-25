/// What the doctor rules found in her own notes. Never a diagnosis, never "all is well".
/// Port of src/components/Health.tsx.
library;

import 'package:material_ui/material_ui.dart';

import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/health.dart';
import '../../../domain/models.dart';
import '../../../ui/controls.dart';
import '../../../ui/icons.g.dart';
import '../../../ui/layout.dart';
import '../../../ui/local_state.dart';
import '../../../ui/motion.dart';
import '../../../ui/paths.dart';
import '../../../ui/tokens.dart';
import 'health_part.dart';

const healthIcons = {
  HealthLevel.unknown: LcIcons.circleHelp,
  HealthLevel.clear: LcIcons.circleCheck,
  HealthLevel.mention: LcIcons.stethoscope,
  HealthLevel.soon: LcIcons.circleAlert,
  HealthLevel.now: LcIcons.phone,
};

class HealthCard extends StatefulWidget {
  const HealthCard({super.key, this.only});

  /// Today shows an urgent note near the top and any other lower down. Null: both.
  final HealthPart? only;

  @override
  State<HealthCard> createState() => _HealthCardState();
}

class _HealthCardState extends LocalState<HealthCard> {
  late final _open = local(false);

  @override
  Widget view(BuildContext context) {
    final session = context.session;
    final profile = session.profile;
    final (:level, :reasons) = health(session.data, profile, session.today);
    // Discreet mode shows the card only when there is something to act on.
    if (session.prefs.discreet && (level == HealthLevel.unknown || level == HealthLevel.clear)) return const SizedBox.shrink();
    final urgent = level == HealthLevel.soon || level == HealthLevel.now;
    if (widget.only != null && (widget.only == HealthPart.urgent) != urgent) return const SizedBox.shrink();

    final c = context.colors;
    String date(ISODate d) => formatDate(d, context.lang, DateStyle.dayMonYear);
    Widget head(String text) => Padding(
      padding: const EdgeInsets.only(top: Space.s1),
      child: Heading(text, style: context.type.heading.copyWith(fontSize: 16, height: 1.5)),
    );

    return Semantics(
      identifier: 'health',
      container: true,
      explicitChildNodes: true,
      label: context.t('health.title'),
      child: Section(
        key: Key('health-${level.name}'),
        panel: !urgent,
        warn: urgent,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Pressable(
                onTap: () => _open.value = !_open.value,
                expanded: _open.value,
                shrink: false,
                radius: Radii.cell,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Space.tap),
                  child: Row(
                    spacing: Space.s3,
                    children: [
                      ExcludeSemantics(child: LcIcon(healthIcons[level]!, size: 24, stroke: 1.75, color: urgent ? c.warnInk : c.ink)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(context.t('health.${level.name}'), style: context.type.strong),
                            Text(
                              context.t('health.why'),
                              style: context.type.sub.copyWith(color: c.muted, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expand(
                open: _open.value,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Space.s2,
                  children: [
                    if (level == HealthLevel.unknown) Text(context.t(profile.stage == Stage.pregnant ? 'health.addPreg' : 'health.add')),
                    for (final r in reasons) ...[
                      head(context.t('rule.${r.id.name}')),
                      if (r.range case (final min, final max)) Text(context.t('health.range', {'min': min, 'max': max})),
                      if (r.dates.isNotEmpty) Text(context.t('health.entries', {'dates': r.dates.map(date).join(', ')})),
                    ],
                    head(context.t('health.checked')),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final id in checkedRules(profile))
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const ExcludeSemantics(child: SizedBox(width: 20, child: Text('•'))),
                              Expanded(child: Text(context.t('rule.${id.name}'))),
                            ],
                          ),
                      ],
                    ),
                    if (profile.hormonal) Text(context.t('health.hormonal')),
                  ],
                ),
              ),
            ],
          ),
          Text(context.t('health.disclaimer'), style: context.type.small),
        ],
      ),
    );
  }
}
