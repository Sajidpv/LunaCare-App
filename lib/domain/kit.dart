/// Port of src/lib/kit.ts.
library;

import '../core/dates.dart';
import 'models.dart';

bool isLow(KitItem item) => !(item.archived ?? false) && item.stock != null && item.lowAt != null && item.stock! <= item.lowAt!;

/// 'YYYY-MM' of the month [back] months before the month of [today].
String monthBefore(ISODate today, int back) {
  var month = '${today.substring(0, 7)}-01';
  for (var i = 0; i < back; i++) {
    month = '${addDays(month, -1).substring(0, 7)}-01';
  }
  return month.substring(0, 7);
}

/// Totals in paise for the last [count] months, oldest first.
List<({String month, int paise})> monthTotals(List<Purchase> purchases, ISODate today, [int count = 6]) => [
  for (var i = 0; i < count; i++)
    if (monthBefore(today, count - 1 - i) case final month)
      (month: month, paise: purchases.where((p) => p.date.startsWith(month)).fold(0, (sum, p) => sum + p.paise)),
];

final _notAmount = RegExp(r'[₹,\s]');
final _amount = RegExp(r'^\d{1,7}(\.\d{1,2})?$');

/// Rupees typed by her, as whole paise. Null if it is not an amount.
int? parseRupees(String text) {
  final clean = text.replaceAll(_notAmount, '');
  if (!_amount.hasMatch(clean)) return null;
  return (double.parse(clean) * 100 + 0.5).floor();
}

/// Grouped as en-IN: the last three digits, then twos.
String formatRupees(int paise) {
  final value = paise.abs();
  var whole = '${value ~/ 100}';
  if (whole.length > 3) {
    var head = whole.substring(0, whole.length - 3);
    final groups = [whole.substring(whole.length - 3)];
    while (head.length > 2) {
      groups.insert(0, head.substring(head.length - 2));
      head = head.substring(0, head.length - 2);
    }
    whole = [head, ...groups].join(',');
  }
  var fraction = '${value % 100}'.padLeft(2, '0');
  if (fraction.endsWith('0')) fraction = fraction.substring(0, 1);
  return '₹${paise < 0 ? '-' : ''}$whole${fraction == '0' ? '' : '.$fraction'}';
}
