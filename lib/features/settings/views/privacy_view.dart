/// Settings, "Privacy": the PIN, the auto-lock and the words about the screen cover.
library;

import 'package:flutter/widgets.dart';

import '../../../app/context_actions.dart';
import '../../../app/session.dart';
import '../../../core/i18n.dart';
import '../../../ui/controls.dart';
import '../../../ui/layout.dart';
import '../../../ui/sheet.dart';
import 'pin_settings.dart';

class PrivacyView extends StatelessWidget {
  const PrivacyView({super.key});

  @override
  Widget build(BuildContext context) => FormColumn(
    children: [
      const PinSettings(),
      Choice<int>(
        label: context.t('set.autoLock'),
        value: context.session.prefs.autoLockMin,
        options: [(0, context.t('set.lockNow')), (1, context.t('set.lock1')), (5, context.t('set.lock5'))],
        onChanged: (v) => context.store.setPrefs((p) => p.copyWith(autoLockMin: v)),
      ),
      Muted(context.t('set.screenCover')),
    ],
  );
}
