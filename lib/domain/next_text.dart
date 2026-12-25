/// The next period in words: one likely day first, then the range it could start in.
/// Port of src/lib/nextText.ts.
library;

import '../core/dates.dart';
import 'models.dart';

/// Values for `next.around`, `next.could`, `clash.range` and `share.text`.
Map<String, Object> nextWords(({ISODate center, ISODate from, ISODate to}) window, Lang lang) {
  final (:center, :from, :to) = window;
  return {
    'date': formatDate(center, lang),
    // "6 and 20 January": the month is said once when both ends share it.
    'from': formatDate(from, lang, from.substring(0, 7) == to.substring(0, 7) ? DateStyle.day : DateStyle.dayMonth),
    'to': formatDate(to, lang),
    'range': formatRange(from, to, lang),
  };
}
