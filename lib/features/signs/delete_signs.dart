/// Removes the check-ins and settings. The age answer stays, so deleting never turns a
/// teen profile back into one that is offered weight fields.
/// Port of src/components/DeleteSigns.tsx.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/context_actions.dart';
import '../../app/session.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';
import '../../ui/sheet.dart';

/// What deleting does to [profile].
List<Op> deleteSignsOps(AppData data, Profile profile) {
  final old = profile.bodySigns;
  return [
    for (final c in data.checkins)
      if (c.profileId == profile.id) Remove(Kind.checkins, c.id),
    Put(
      old == null
          ? profile
          : profile.copyWith(
              bodySigns: () =>
                  BodySigns(enabled: false, track: const [], showWeight: false, showWaist: false, hideFood: false, level: PlanLevel.beginner, adult: old.adult),
            ),
    ),
  ];
}

Future<void> showDeleteSigns(BuildContext context) async {
  // The page that asked may be gone by the time she answers.
  final root = Navigator.of(context, rootNavigator: true).context;
  final id = root.read<SessionCubit>().session!.profile.id;
  final yes = await askLc(root, title: root.t('signs.delete'), body: root.t('signs.deleteAsk'), confirm: root.t('action.delete'), danger: true);
  if (!yes || !root.mounted) return;
  final data = root.fresh;
  final profile = data.profiles.where((p) => p.id == id).firstOrNull;
  if (profile == null) return;
  final said = root.t('daily.removed');
  // No Undo: she was asked, and deleting means deleting.
  unawaited(root.save(deleteSignsOps(data, profile)));
  root.toast(said);
}
