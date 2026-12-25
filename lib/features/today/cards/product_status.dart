/// Port of src/components/prod/Status.tsx: the overdue notice for a cup or tampon, which can
/// only be answered, not dismissed, and otherwise the line saying when she last changed.
library;

import 'package:material_ui/material_ui.dart';

import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/daily.dart';
import '../../../domain/ics.dart';
import '../../../domain/models.dart';
import '../../../domain/products.dart';
import '../../../platform/device.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/tokens.dart';
import '../../kit/change_sheet.dart';

/// One timed event, some hours from a change, with a neutral title.
Future<void> _addReminder(String profileId, RoutineTick from, int hours, String title) async {
  final total = int.parse(from.time.substring(0, 2)) * 60 + int.parse(from.time.substring(3)) + hours * 60;
  String two(int n) => '$n'.padLeft(2, '0');
  LockHold.hold();
  final event = IcsEvent(
    uid: 'prod-$profileId@thinkal',
    title: title,
    start: addDays(from.date, total ~/ 1440),
    time: '${two(total ~/ 60 % 24)}:${two(total % 60)}',
  );
  await Device.instance.saveFile('lunacare-reminder.ics', buildIcs([event], DateTime.now()), 'text/calendar');
}

class ProductStatus extends StatelessWidget {
  const ProductStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    if (session.profile.stage == Stage.pregnant) return const SizedBox.shrink();
    // The hours pass while the page is open.
    return Ticking(every: const Duration(seconds: 30), builder: (context) => _line(context, session, timeLocal()));
  }

  Widget _line(BuildContext context, AppSession session, String clock) {
    final AppSession(:data, :profile, :today) = session;
    final held = inside(data, profile, today, clock);
    final last = changes(data, profile.id).firstOrNull;
    final ago = last == null ? -1 : minutesSince(last, today, clock);

    if (held != null && held.over) {
      final product = held.product;
      final ink = context.colors.warnInk;
      return Semantics(
        container: true,
        explicitChildNodes: true,
        liveRegion: true,
        child: Panel(
          warn: true,
          children: [
            Text(context.t('prod.over.${product.name}', {'n': held.minutes ~/ 60}), style: context.type.strong),
            Links(
              children: [
                if (product == ProductId.cup) LcButton(context.t('prod.emptied'), color: ink, onTap: () => recordChange(context, ProductId.cup)),
                LcButton(context.t('prod.out'), color: ink, onTap: () => recordChange(context, product, out: true)),
                LcButton(context.t('prod.forgot'), color: ink, onTap: () => recordChange(context, product, out: true)),
              ],
            ),
          ],
        ),
      );
    }
    if (last == null || ago < 0 || ago >= 48 * 60 || (held == null && !isPeriodDay(data, profile, today, today))) return const SizedBox.shrink();
    final changed = last.product;
    final out = last.out ?? false;
    final what = changed == null
        ? context.t('prod.changed')
        : out
        ? '${context.t('prod.${changed.name}')}: ${context.t('prod.out')}'
        : context.t('prod.did.${changed.name}');
    final h = ago ~/ 60;
    final every = changed == null || out ? null : (profile.products?.remindH?[changed]);
    final remind = every != null && every != 0;
    return TestId(
      'change-status',
      child: Panel(
        children: [
          Text(context.t(h != 0 ? 'prod.last' : 'prod.lastNow', {'what': what, 'n': h, 'time': formatTime(last.time, context.lang)})),
          if (held != null || remind)
            Links(
              children: [
                if (held != null)
                  LcButton(
                    context.t('prod.takeOut', {'name': context.t('prod.${held.product.name}')}),
                    onTap: () => recordChange(context, held.product, out: true),
                  ),
                if (remind)
                  LcButton(context.t('prod.addCal'), kind: ButtonKind.plain, onTap: () => _addReminder(profile.id, last, every, context.t('prod.icsTitle'))),
              ],
            ),
        ],
      ),
    );
  }
}
