/// Her own words where she wrote some, else the app's.
library;

import 'package:flutter/widgets.dart';

import '../../app/session.dart';
import '../../core/dates.dart';
import '../../core/i18n.dart';
import '../../domain/models.dart';

/// Port of src/components/useItemName.ts.
String itemName(BuildContext context, RoutineItem? item) {
  if (item == null) return context.t('daily.custom');
  if (item.name case final name? when name.isNotEmpty) return name;
  final using = context.session.profile.products?.using ?? const [];
  // The change row uses the words of what she uses.
  if (item.kind == RoutineKind.change && using.isNotEmpty) return context.t(using.length > 1 ? 'prod.changed' : 'prod.did.${using.first.name}');
  return context.t('daily.${item.kind.name}');
}

/// A built-in symptom is translated; one she wrote herself is shown as written.
String symptomName(BuildContext context, String id) => SymptomId.values.any((s) => s.name == id) ? context.t('symptom.$id') : id;

/// The schedule and notes of a medicine as short phrases. Port of medicineText.ts.
List<String> medicineDetail(KitItem item, Translate t, Lang lang) {
  String weekdayName(int d) => formatDate('2026-11-0${d + 1}', lang, DateStyle.weekdayShort);
  return [
    switch (item.when) {
      Schedule.weekdays => (item.days ?? const []).map(weekdayName).join(' '),
      Schedule.interval => t('med.everyN', {'n': item.every ?? 2}),
      Schedule.period || Schedule.asNeeded || Schedule.pack => t('med.s.${item.when!.name}'),
      Schedule.daily || null => t('med.s.daily'),
    },
    if (item.food case final food?) t('med.${food.name}'),
    if (item.purpose case final p?) t('med.sumFor', {'what': p == Purpose.other && (item.forText ?? '').isNotEmpty ? item.forText! : t('med.for.${p.name}')}),
    if (item.prescriber case final who?) t('med.sumBy', {'who': who}),
    if (item.start case final date?) t('med.from', {'date': formatDate(date, lang)}),
    if (item.end case final date?) t('med.until', {'date': formatDate(date, lang)}),
  ].where((s) => s.isNotEmpty).toList();
}
