/// Port of src/components/contra/Pin.tsx: asked once, when private notes are first turned on
/// without a PIN.
library;

import 'package:flutter/widgets.dart';

import '../../app/context_actions.dart';
import '../../app/navigation.dart';
import '../../app/routes.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';
import '../../ui/controls.dart';
import '../../ui/sheet.dart';

/// "Set a PIN?". Ask only when [shouldAskPin].
Future<void> showPinAsk(BuildContext context) => showLcSheet<void>(
  context,
  title: context.t('contra.pin'),
  body: (context) => FormColumn(
    children: [
      Text(context.t('contra.pinScope')),
      ActionRow(
        children: [
          LcButton(context.t('ec.notNow'), onTap: () => Navigator.pop(context)),
          LcButton(context.t('contra.setPin'), kind: ButtonKind.primary, onTap: () => _toPinSettings(context)),
        ],
      ),
    ],
  ),
);

/// Every sheet is closed first, the one the question was asked from too (the log sheet), so
/// that the settings are not hidden behind it.
void _toPinSettings(BuildContext sheet) {
  final navigator = Navigator.of(sheet, rootNavigator: true);
  navigator.popUntil((route) => route.settings is Page);
  navigator.context.open('${Routes.settings}#privacy');
}

/// False once she has answered, or with a PIN already on.
bool shouldAskPin(BuildContext context, Profile profile) => !context.store.state.pinEnabled && profile.dismissed['pinAsk'] == null;

Profile markPinAsked(Profile profile) => profile.copyWith(dismissed: {...profile.dismissed, 'pinAsk': '1'});
