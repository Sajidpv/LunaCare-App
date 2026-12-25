/// Lengths and ranges the screens and the file checks share. Port of src/lib/limits.ts.
library;

import 'models.dart';

const ISODate minDate = '1950-01-01';
const maxProfiles = 8;

abstract final class Limits {
  static const name = 40;
  static const note = 1000;
  static const tempC = (34, 43);
  static const weightKg = (20, 300);
  static const sleepH = (0, 24);
  static const tickNote = 200;
  static const tickMinutes = (0, 1440);
  static const otherMin = (0, 3000);
  static const waistCm = (40, 200);
  static const reason = 200;
  static const place = 80;
  static const taps = (0, 999);
  static const rows = 200;
  static const tests = 30;
}

/// Whole hours a reminder may be set to, and its starting value.
const Map<ProductId, ({int min, int max, int? start})> remindLimits = {
  ProductId.pad: (min: 2, max: 8, start: 6),
  ProductId.tampon: (min: 2, max: 8, start: 6),
  ProductId.cup: (min: 2, max: 12, start: 8),
  ProductId.cloth: (min: 2, max: 8, start: null),
  ProductId.underwear: (min: 2, max: 8, start: 6),
};
