/// Age from the optional birth month and year. Port of src/lib/age.ts.
library;

import 'models.dart';

/// Months since 1 January of year 0. [ym] begins 'YYYY-MM'.
int monthIndex(String ym) => int.parse(ym.substring(0, 4)) * 12 + int.parse(ym.substring(5, 7)) - 1;
String indexMonth(int i) => '${(i ~/ 12).toString().padLeft(4, '0')}-${(i % 12 + 1).toString().padLeft(2, '0')}';

/// Completed months of age, at the youngest the dates allow: the birthday may not have come
/// yet in the birth month, and an unknown month counts as December.
int? ageMonths(Profile profile, ISODate today) {
  final year = profile.birthYear;
  if (year == null) return null;
  return monthIndex(today) - (year * 12 + (profile.birthMonth ?? 12) - 1) - 1;
}

/// True only when a birth date says so. An unknown age is handled by each feature.
bool isMinor(Profile profile, ISODate today) {
  final months = ageMonths(profile, today);
  return months != null && months < 18 * 12;
}
