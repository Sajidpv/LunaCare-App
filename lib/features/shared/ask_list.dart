/// Shared by the visits and contacts screens. Port of src/components/care.tsx.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../core/ids.dart';
import '../../domain/ics.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../domain/visits.dart';
import '../../platform/device.dart';
import '../../ui/controls.dart';
import '../../ui/local_state.dart';
import '../../ui/tokens.dart';

class CalendarButton extends StatelessWidget {
  const CalendarButton({super.key, required this.plan});
  final Plan plan;

  @override
  Widget build(BuildContext context) => LcButton(
    context.t('care.toCalendar'),
    onTap: () {
      LockHold.hold();
      // The title never names the doctor or the reason.
      unawaited(Device.instance.saveFile('lunacare-reminders.ics', buildIcs([planEvent(plan, context.t('care.reminder'))], DateTime.now()), 'text/calendar'));
    },
  );
}

/// A tick list she writes herself: questions for the doctor, or things to tell the ASHA.
class AskListView extends StatefulWidget {
  const AskListView({super.key, required this.list, required this.label});
  final AskList list;
  final String label;

  @override
  State<AskListView> createState() => _AskListViewState();
}

class _AskListViewState extends LocalState<AskListView> {
  late final _text = local('');

  @override
  Widget view(BuildContext context) {
    final AppSession(:data, :profile) = context.session;
    final items = asksFor(data, profile.id, widget.list);

    void add() {
      final text = _text.value.trim();
      if (text.isEmpty) return;
      final order = min(10000, (items.lastOrNull?.order ?? 0) + 1);
      unawaited(
        context.run([Put(AskItem(id: newId(), profileId: profile.id, list: widget.list, text: text, done: false, order: order))], context.t('care.saved')),
      );
      _text.value = '';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s3,
      children: [
        if (items.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in items)
                // At large text the button's word wraps, so the switch keeps its room.
                LayoutBuilder(
                  key: ValueKey(a.id),
                  builder: (context, box) => Row(
                    spacing: Space.s2,
                    children: [
                      Expanded(
                        child: LcSwitch(
                          label: a.text,
                          value: a.done,
                          onChanged: (done) => context.run([Put(a.copyWith(done: done))], context.t('care.saved')),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
                        child: LcButton(
                          context.t('care.delete'),
                          kind: ButtonKind.plain,
                          label: '${context.t('care.delete')}: ${a.text}',
                          onTap: () => context.run([Remove(Kind.asks, a.id)], context.t('care.deleted')),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.s2,
          children: [
            LcField(label: widget.label, value: _text.value, maxLength: Limits.tickNote, onChanged: (v) => _text.value = v, onSubmitted: (_) => add()),
            LcButton(context.t('care.add'), onTap: add),
          ],
        ),
      ],
    );
  }
}
