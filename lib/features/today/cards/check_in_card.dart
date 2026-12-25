/// Port of src/components/CheckIn.tsx: the check-in button near the top of Today. Its sheet may
/// open by itself once a day, and never over a warning.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../core/dates.dart';
import '../../../core/i18n.dart';
import '../../../domain/checkin.dart';
import '../../../domain/health.dart';
import '../../../domain/models.dart';
import '../../../domain/ops.dart';
import '../../../domain/products.dart';
import '../../../ui/controls.dart';
import '../../../ui/icons.g.dart';
import '../../../ui/motion.dart';
import '../../../ui/paths.dart';
import '../../../ui/sheet.dart';
import '../../../ui/tokens.dart';
import '../../shared/log_sheet.dart';
import '../quick_sheet.dart';

/// Whether the sheet may open by itself now.
bool mayOfferCheckIn(AppData data, Prefs prefs, Profile profile, ISODate today, String now) =>
    prefs.checkInAuto != false &&
    !prefs.discreet &&
    profile.dismissed['checkin'] != today &&
    // Not on the day the profile was made, straight after the welcome screens.
    todayLocal(DateTime.parse(profile.createdAt).toLocal()).compareTo(today) < 0 &&
    !checkIn(data, profile, today).started &&
    // Nothing may cover a doctor or danger notice she has not dismissed.
    !health(data, profile, today).reasons.any((r) => profile.dismissed['flag:${r.id}'] == null) &&
    !(inside(data, profile, today, now)?.over ?? false);

/// A sheet or dialog is open over the pages.
bool _covered(BuildContext context) {
  Route<Object?>? top;
  // Looks at the top route; nothing is closed.
  Navigator.of(context, rootNavigator: true).popUntil((route) {
    top = route;
    return true;
  });
  return top is PopupRoute;
}

class CheckInCard extends StatefulWidget {
  const CheckInCard({super.key});

  @override
  State<CheckInCard> createState() => _CheckInCardState();
}

class _CheckInCardState extends State<CheckInCard> {
  /// The day it has been decided for: once when Today is shown, never because of something
  /// typed afterwards.
  ISODate? _decided;

  void _offer() {
    if (!mounted) return;
    final s = context.read<SessionCubit>().session;
    if (s == null) return;
    final AppSession(:prefs, :profile, :today) = s;
    if (!mayOfferCheckIn(context.fresh, prefs, profile, today, timeLocal()) || _covered(context)) return;
    final first = profile.dismissed['checkin'] == null;
    unawaited(_open(auto: true, first: first));
    unawaited(
      context.save([
        Put(profile.copyWith(dismissed: {...profile.dismissed, 'checkin': today})),
      ]),
    );
  }

  Future<void> _open({required bool auto, required bool first}) async {
    // This card can be gone by the time the sheet closes.
    final root = Navigator.of(context, rootNavigator: true).context;
    final today = context.read<SessionCubit>().session!.today;
    final more = await showLcSheet<bool>(
      root,
      title: root.t('checkin.title'),
      body: (sheet) => CheckInBody(auto: auto, first: first, onMore: () => Navigator.pop(sheet, true)),
    );
    if ((more ?? false) && root.mounted) await showLogSheet(root, today);
  }

  @override
  Widget build(BuildContext context) {
    final AppSession(:data, :profile, :today) = context.session;
    // Coming back to Today from a page over it counts as Today being shown again.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
      _decided = null;
    } else if (_decided != today) {
      _decided = today;
      // After the screen is drawn.
      WidgetsBinding.instance.addPostFrameCallback((_) => _offer());
    }

    final c = context.colors;
    final (total: total, left: left, started: _) = checkIn(data, profile, today);
    return Padding(
      // `.checkIn`: 12 above and below, on top of the next part's own space.
      padding: const EdgeInsets.symmetric(vertical: Space.s3),
      child: Reveal(
        child: Pressable(
          onTap: () => _open(auto: false, first: false),
          child: Container(
            constraints: const BoxConstraints(minHeight: Space.tap),
            padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s2),
            decoration: BoxDecoration(
              border: Border.all(color: c.control),
              borderRadius: const BorderRadius.all(Radii.pill),
            ),
            child: Row(
              spacing: Space.s2,
              children: [
                LcIcon(left > 0 ? LcIcons.clipboardList : LcIcons.circleCheck),
                Expanded(
                  child: Text(
                    left > 0 ? context.t('checkin.button', {'left': left, 'total': total}) : context.t('checkin.done'),
                    textAlign: TextAlign.center,
                    style: context.type.label,
                  ),
                ),
                const LcIcon(LcIcons.chevronRight),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
