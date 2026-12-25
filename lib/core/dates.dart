/// Calendar days without a timezone. Port of src/lib/dates.ts.
///
/// The words and patterns below are what the browsers' Intl prints for en-IN and ml-IN with
/// Latin digits; test/fixtures/dates.json holds its output and dates_test.dart compares.
library;

import '../domain/models.dart';

final _pattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
const _msPerDay = 86400000;

/// Integer day number (days since 1970-01-01).
int toDay(ISODate iso) {
  final m = _pattern.firstMatch(iso);
  if (m == null) throw RangeError('Invalid ISODate');
  return DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!)).millisecondsSinceEpoch ~/ _msPerDay;
}

String _two(int n) => n.toString().padLeft(2, '0');

ISODate fromDay(int day) {
  final d = DateTime.fromMillisecondsSinceEpoch(day * _msPerDay, isUtc: true);
  return '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';
}

/// True only for a real calendar date in YYYY-MM-DD form.
bool isISODate(Object? value) => value is String && _pattern.hasMatch(value) && fromDay(toDay(value)) == value;

ISODate addDays(ISODate iso, int n) => fromDay(toDay(iso) + n);

/// a − b in days.
int diffDays(ISODate a, ISODate b) => toDay(a) - toDay(b);

/// The same day [n] months on, or the month's last day.
ISODate addMonths(ISODate date, int n) {
  final [y, m, d] = date.split('-').map(int.parse).toList();
  int first(int month) => DateTime.utc(y, month).millisecondsSinceEpoch ~/ _msPerDay;
  final a = first(m + n) + d - 1;
  final b = first(m + n + 1) - 1;
  return fromDay(a < b ? a : b);
}

/// 0 = Sunday.
int weekday(ISODate iso) => (toDay(iso) + 4) % 7;

/// The device's clock, which [todayLocal] and [timeLocal] read. Widget tests stop it, so that
/// what is due by now does not depend on the hour they are run at.
DateTime Function() wallClock = DateTime.now;

/// UI only: the calendar day on this device.
ISODate todayLocal([DateTime? now]) {
  final d = now ?? wallClock();
  return '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';
}

int msUntilLocalMidnight([DateTime? now]) {
  final d = now ?? DateTime.now();
  return DateTime(d.year, d.month, d.day + 1).difference(d).inMilliseconds;
}

/// UI only: the clock time on this device, 'HH:MM'.
String timeLocal([DateTime? now]) {
  final d = now ?? wallClock();
  return '${_two(d.hour)}:${_two(d.minute)}';
}

/// The Intl option sets the app uses, by the parts they show.
enum DateStyle {
  /// 6 · {day}
  day,

  /// 6 December · {day, month: long}. The default.
  dayMonth,

  /// 6 December 2026
  dayMonthYear,

  /// 6 Dec · {day, month: short}
  dayMon,

  /// 6 Dec 2026
  dayMonYear,

  /// December
  month,

  /// December 2026
  monthYear,

  /// Dec
  mon,

  /// Dec 2026
  monYear,

  /// Sunday
  weekday,

  /// Sun
  weekdayShort,

  /// S
  weekdayNarrow,

  /// Sunday, 6 December
  weekdayDayMonth,

  /// Sun, 6 December
  weekdayShortDayMonth,
}

const _months = {
  Lang.en: ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'],
  Lang.ml: ['ജനുവരി', 'ഫെബ്രുവരി', 'മാർച്ച്', 'ഏപ്രിൽ', 'മേയ്', 'ജൂൺ', 'ജൂലൈ', 'ഓഗസ്റ്റ്', 'സെപ്റ്റംബർ', 'ഒക്‌ടോബർ', 'നവംബർ', 'ഡിസംബർ'],
};
const _mons = {
  Lang.en: ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'],
  Lang.ml: ['ജനു', 'ഫെബ്രു', 'മാർ', 'ഏപ്രി', 'മേയ്', 'ജൂൺ', 'ജൂലൈ', 'ഓഗ', 'സെപ്റ്റം', 'ഒക്ടോ', 'നവം', 'ഡിസം'],
};
const _days = {
  Lang.en: ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'],
  Lang.ml: ['ഞായറാഴ്‌ച', 'തിങ്കളാഴ്‌ച', 'ചൊവ്വാഴ്‌ച', 'ബുധനാഴ്‌ച', 'വ്യാഴാഴ്‌ച', 'വെള്ളിയാഴ്‌ച', 'ശനിയാഴ്‌ച'],
};
const _daysShort = {
  Lang.en: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
  Lang.ml: ['ഞായർ', 'തിങ്കൾ', 'ചൊവ്വ', 'ബുധൻ', 'വ്യാഴം', 'വെള്ളി', 'ശനി'],
};
const _daysNarrow = {
  Lang.en: ['S', 'M', 'T', 'W', 'T', 'F', 'S'],
  Lang.ml: ['ഞാ', 'തി', 'ചൊ', 'ബു', 'വ്യാ', 'വെ', 'ശ'],
};

String formatDate(ISODate iso, Lang lang, [DateStyle style = DateStyle.dayMonth]) {
  final [y, m, d] = iso.split('-').map(int.parse).toList();
  final ml = lang == Lang.ml;
  final long = _months[lang]![m - 1];
  final short = _mons[lang]![m - 1];
  String dm(String month) => ml ? '$month $d' : '$d $month';
  String my(String month) => ml ? '$y $month' : '$month $y';
  String dmy(String month) => ml ? '$y $month $d' : '$d $month $y';
  String wdm(String day) => ml ? '${dm(long)}, $day' : '$day, ${dm(long)}';
  return switch (style) {
    DateStyle.day => '$d',
    DateStyle.dayMonth => dm(long),
    DateStyle.dayMonthYear => dmy(long),
    DateStyle.dayMon => dm(short),
    DateStyle.dayMonYear => dmy(short),
    DateStyle.month => long,
    DateStyle.monthYear => my(long),
    DateStyle.mon => short,
    DateStyle.monYear => my(short),
    DateStyle.weekday => _days[lang]![weekday(iso)],
    DateStyle.weekdayShort => _daysShort[lang]![weekday(iso)],
    DateStyle.weekdayNarrow => _daysNarrow[lang]![weekday(iso)],
    DateStyle.weekdayDayMonth => wdm(_days[lang]![weekday(iso)]),
    DateStyle.weekdayShortDayMonth => wdm(_daysShort[lang]![weekday(iso)]),
  };
}

/// Only [DateStyle.dayMonth], [DateStyle.dayMonthYear] and [DateStyle.monthYear], which are
/// all the app asks for.
String formatRange(ISODate from, ISODate to, Lang lang, [DateStyle style = DateStyle.dayMonth]) {
  final hasYear = style != DateStyle.dayMonth;
  // A short span over New Year reads better without the two years.
  if (!hasYear && from.substring(0, 4) != to.substring(0, 4) && diffDays(to, from) < 180) {
    return '${formatDate(from, lang, style)} – ${formatDate(to, lang, style)}';
  }
  return intlRange(from, to, lang, style);
}

/// What Intl.DateTimeFormat.formatRange prints, with its thin spaces (U+2009) around the dash. Public for its test.
String intlRange(ISODate from, ISODate to, Lang lang, DateStyle style) {
  final [y1, m1, d1] = from.split('-').map(int.parse).toList();
  final [y2, m2, d2] = to.split('-').map(int.parse).toList();
  final a = _months[lang]![m1 - 1];
  final b = _months[lang]![m2 - 1];
  final ml = lang == Lang.ml;
  if (style == DateStyle.monthYear) {
    if (y1 != y2) return ml ? '$y1 $a – $y2 $b' : '$a $y1 – $b $y2';
    if (m1 != m2) return ml ? '$y1 $a–$b' : '$a – $b $y1';
    return formatDate(from, lang, style);
  }
  assert(style == DateStyle.dayMonth || style == DateStyle.dayMonthYear, 'No range words for $style');
  if (from == to) return formatDate(from, lang, style);
  if (y1 != y2) return ml ? '$y1 $a $d1 – $y2 $b $d2' : '$d1 $a $y1 – $d2 $b $y2';
  final year = style == DateStyle.dayMonthYear;
  if (ml) {
    final head = year ? '$y1 ' : '';
    return m1 == m2 ? '$head$a $d1 – $d2' : '$head$a $d1 – $b $d2';
  }
  final tail = year ? ' $y1' : '';
  return m1 == m2 ? '$d1–$d2 $a$tail' : '$d1 $a – $d2 $b$tail';
}

/// 'HH:MM' in the reader's language, for example "8:15 am".
String formatTime(String time, Lang lang) {
  final [h, m] = time.split(':').map(int.parse).toList();
  final half = lang == Lang.ml ? (h < 12 ? 'AM' : 'PM') : (h < 12 ? 'am' : 'pm');
  return '${h % 12 == 0 ? 12 : h % 12}:${_two(m)} $half';
}
