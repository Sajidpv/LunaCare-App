/// Port of src/components/outlookText.ts.
library;

import 'package:flutter/widgets.dart';

import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/first_period.dart';

/// The window in words: months only, never a day.
String outlookText(BuildContext context, Outlook o) {
  if (o.anyTime) return context.t('first.anyTime');
  final Outlook(:from, :to) = o;
  if (from == null || to == null) return context.t('first.general');
  final range = from == to ? formatDate('$from-01', context.lang, DateStyle.monthYear) : formatRange('$from-01', '$to-01', context.lang, DateStyle.monthYear);
  return context.t('first.window', {'range': range});
}
