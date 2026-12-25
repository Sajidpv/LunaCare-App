/// Port of src/components/Daily.tsx PresetOffer.
library;

import 'package:flutter/widgets.dart';

import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../domain/models.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../preset_sheet.dart';

class PresetOffer extends StatelessWidget {
  const PresetOffer({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.session;
    final show = s.profile.stage != Stage.pregnant && !(s.profile.daily?.presetOffered ?? false) && s.periods.isNotEmpty;
    if (!show) return const SizedBox.shrink();
    return Section(
      panel: true,
      index: 3,
      children: [
        Text(context.t('daily.presetAsk')),
        Links(children: [LcButton(context.t('daily.preset'), onTap: () => showPresetSheet(context))]),
      ],
    );
  }
}
