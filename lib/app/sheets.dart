/// The two sheets the frame itself opens, kept here so that the frame does not depend on the
/// features that fill them.
library;

import 'package:flutter/widgets.dart';

import '../core/i18n.dart';
import '../features/settings/profile_sheet.dart';
import '../features/today/quick_sheet.dart';
import '../ui/sheet.dart';

/// Profile switcher and "Add a profile".
Future<void> showProfileSheet(BuildContext context) => showLcSheet<void>(context, title: context.t('profile.switch'), body: (_) => const ProfileSheetBody());

/// The round + in the navigation.
Future<void> showQuickSheet(BuildContext context) => showLcSheet<void>(context, title: context.t('checkin.title'), body: (_) => const QuickSheetBody());
