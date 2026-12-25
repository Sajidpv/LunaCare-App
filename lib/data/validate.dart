/// Checks raw JSON before it becomes a model. Port of src/lib/validate.ts.
///
/// Each check reads the raw map, names the first bad field by its path (`logs[3].date`) and
/// keeps only the keys it knows; the model is then built from that clean map.
library;

import '../core/dates.dart';
import '../domain/limits.dart';
import '../domain/models.dart';
import 'migrate.dart';

sealed class Result<T> {
  const Result();
}

class Valid<T> extends Result<T> {
  const Valid(this.value);
  final T value;
}

class BadField<T> extends Result<T> {
  const BadField(this.field);
  final String field;
}

class _Invalid implements Exception {
  const _Invalid(this.field);
  final String field;
}

typedef _Obj = Map<String, Object?>;
typedef _Check<T> = T Function(Object? value, String field);

Never _fail(String field) => throw _Invalid(field);

_Obj _object(Object? v, String f) => v is Map && v.keys.every((k) => k is String) ? v.cast<String, Object?>() : _fail(f);

_Check<String> _text(int max, [int min = 0]) =>
    (v, f) => v is String && v.length <= max && v.trim().length >= min ? v : _fail(f);
final _id = _text(64, 1);

/// JSON has one kind of number: a whole one comes back as an int.
_Check<num> _num((num, num) range, {bool integer = false}) => (v, f) {
  if (v is! num || !v.isFinite || v < range.$1 || v > range.$2) _fail(f);
  final whole = v == v.truncateToDouble();
  if (integer && !whole) _fail(f);
  return whole ? v.toInt() : v;
};
_Check<num> _int(num min, num max) => _num((min, max), integer: true);

bool _bool(Object? v, String f) => v is bool ? v : _fail(f);

/// Returns the option itself, so that `1.0` is read as `1`.
_Check<T> _oneOf<T>(List<T> options) => (v, f) {
  for (final option in options) {
    if (option == v) return option;
  }
  _fail(f);
};

/// An enum by its stored text.
_Check<String> _wired(List<Enum> values) => _oneOf([for (final v in values) wireOf(v)]);

_Check<List<T>> _list<T>(_Check<T> item, int max) =>
    (v, f) => v is List && v.length <= max ? [for (var i = 0; i < v.length; i++) item(v[i], '$f[$i]')] : _fail(f);
_Check<List<String>> _each(List<Enum> values) => _list(_wired(values), values.length);

_Check<String> _date(ISODate max) =>
    (v, f) => v is String && isISODate(v) && v.compareTo(minDate) >= 0 && v.compareTo(max) <= 0 ? v : _fail(f);

String _timestamp(Object? v, String f) => v is String && v.length <= 40 && DateTime.tryParse(v) != null ? v : _fail(f);

final _timePattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
String _time(Object? v, String f) => v is String && _timePattern.hasMatch(v) ? v : _fail(f);

/// Reads one object. An absent key is skipped; a key that is there, even as `null`, is checked.
class _Reader {
  _Reader(Object? value, this.path) : o = _object(value, path);

  final _Obj o;
  final String path;

  /// What has been read so far: the clean object.
  final _Obj out = {};

  String at(String key) => path.isEmpty ? key : '$path.$key';

  T req<T>(String key, _Check<T> check) {
    final value = check(o[key], at(key));
    out[key] = value;
    return value;
  }

  T? opt<T>(String key, _Check<T> check) => o.containsKey(key) ? req(key, check) : null;
}

Result<T> _wrap<T>(T Function() build) {
  try {
    return Valid(build());
  } on _Invalid catch (e) {
    return BadField(e.field);
  }
}

const _unsafeKeys = {'__proto__', 'constructor', 'prototype'};

_Obj _stringMap(Object? v, String f) {
  final entries = [..._object(v, f).entries.where((e) => !_unsafeKeys.contains(e.key))];
  if (entries.length > 200) _fail(f);
  return {for (final e in entries) e.key: _text(2000)(e.value, '$f.${e.key}')};
}

/// [years] on from [today]. The result is only compared, so it need not be a real day.
ISODate _yearsOn(ISODate today, int years, [String? monthDay]) => '${int.parse(today.substring(0, 4)) + years}${monthDay ?? today.substring(4)}';

_Check<_Obj> _products(ISODate today) => (v, f) {
  final p = _Reader(v, f);
  final using = p.req('using', _each(ProductId.values));
  if (using.toSet().length != using.length) _fail('$f.using');
  final replaceOn = _date(_yearsOn(today, 15));
  p.opt('adult', _bool);
  p.opt('remindH', (x, at) {
    final h = _Reader(x, at);
    for (final k in ProductId.values) {
      final limit = remindLimits[k]!;
      h.opt(wireOf(k), _int(limit.min, limit.max));
    }
    return h.out;
  });
  p.opt('supply', (x, at) {
    final s = _Reader(x, at);
    s.opt('pad', _id);
    s.opt('tampon', _id);
    return s.out;
  });
  p.opt('cup', (x, at) {
    final c = _Reader(x, at);
    c.opt('startedOn', _date(today));
    c.opt('boiledOn', _date(today));
    c.opt('replaceOn', replaceOn);
    c.opt('askAmount', _bool);
    return c.out;
  });
  p.opt('washable', (x, at) {
    final w = _Reader(x, at);
    _Obj one(Object? y, String g) {
      final r = _Reader(y, g);
      r.opt('replaceOn', replaceOn);
      return r.out;
    }

    w.opt('cloth', one);
    w.opt('underwear', one);
    return w.out;
  });
  return p.out;
};

const _kindsOfMethod = {
  'injection': [MethodKind.antara],
  'copper': [MethodKind.cu380a, MethodKind.cu375],
};

_Check<_Obj> _contra(ISODate today) => (v, f) {
  final c = _Reader(v, f);
  final ahead = _date(_yearsOn(today, 15, '-12-31'));
  final past = _date(today);
  final uses = c.req(
    'uses',
    _list((x, at) {
      final u = _Reader(x, at);
      final method = u.req('method', _wired(MethodId.values));
      u.req('id', _id);
      final start = u.req('start', past);
      final end = u.opt('end', past);
      u.opt('kind', _wired(_kindsOfMethod[method] ?? const []));
      final shots = u.opt('shots', _list(past, 80));
      u.opt('due', ahead);
      u.opt('replaceBy', ahead);
      u.opt('afterBirth', _bool);
      u.opt('birth', past);
      u.opt('confirmed', past);
      u.opt('checked', past);
      u.opt('strings', _bool);
      u.opt('itemIds', _list(_id, 10));
      if (end != null && end.compareTo(start) < 0) _fail('$at.end');
      if (shots != null) {
        for (var i = 1; i < shots.length; i++) {
          if (shots[i].compareTo(shots[i - 1]) < 0) _fail('$at.shots');
        }
      }
      return u.out;
    }, 30),
  );
  if (uses.where((u) => !u.containsKey('end')).length > 1) _fail('$f.uses');
  c.req('show', _bool);
  c.opt('adult', _bool);
  c.opt('trying', _bool);
  c.opt('onCalendar', _bool);
  return c.out;
};

final _monthPattern = RegExp(r'^(19|20)\d\d-(0[1-9]|1[0-2])$');

Result<Profile> validateProfile(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _Reader(v, path);
  r.req('id', _id);
  r.req('name', _text(Limits.name, 1));
  r.req('createdAt', _timestamp);
  r.req('stage', _wired(Stage.values));
  r.opt('typicalCycle', _int(15, 90));
  r.opt('typicalPeriod', _int(1, 14));
  r.req('alwaysUseTypical', _bool);
  r.req('hormonal', _bool);
  r.req('showFertile', _bool);
  r.req('showIntimacy', _bool);
  // Read so that older backups keep what she uses.
  r.opt('product', _oneOf(const ['pad', 'cup', 'both', 'other']));
  r.opt('products', _products(today));
  r.opt('peri', (x, f) {
    final p = _Reader(x, f);
    p.req('on', _bool);
    p.req('since', _date(today));
    p.opt('confirmedGap', _date(today));
    return p.out;
  });
  r.opt('bodyNotes', (x, f) {
    final b = _Reader(x, f);
    b.req('mucus', _bool);
    b.req('basal', _bool);
    return b.out;
  });
  r.opt('customSymptoms', _list(_text(Limits.name, 1), 20));
  r.opt('birthDay', _int(1, 31));
  r.opt('pregnancy', (x, f) {
    final p = _Reader(x, f);
    final basis = p.req('basis', _wired(PregnancyBasis.values));
    p.req('date', _date(basis == PregnancyBasis.dueDate.name ? addDays(today, 280) : today));
    p.req('startedOn', _date(today));
    return p.out;
  });
  r.req(
    'pastPregnancies',
    _list((x, f) {
      final p = _Reader(x, f);
      final from = p.req('from', _date(today));
      final to = p.req('to', _date(today));
      return to.compareTo(from) >= 0 ? p.out : _fail('$f.to');
    }, 50),
  );
  r.req('dismissed', _stringMap);
  r.opt('bodySigns', (x, f) {
    final b = _Reader(x, f);
    b.req('enabled', _bool);
    b.opt('adult', _bool);
    b.opt('told', _wired(Told.values));
    b.req('track', _each(SignId.values));
    b.req('showWeight', _bool);
    b.req('showWaist', _bool);
    b.req('hideFood', _bool);
    b.req('level', _wired(PlanLevel.values));
    return b.out;
  });
  r.opt('daily', (x, f) {
    final d = _Reader(x, f);
    d.req('hidden', _bool);
    d.req('presetOffered', _bool);
    return d.out;
  });
  r.opt('relation', _wired(Relation.values));
  r.opt('birthYear', _int(1900, int.parse(today.substring(0, 4))));
  r.opt('birthMonth', _int(1, 12));
  r.opt('puberty', (x, f) {
    final p = _Reader(x, f);
    String month(Object? v, String at) => v is String && _monthPattern.hasMatch(v) && v.compareTo(today.substring(0, 7)) <= 0 ? v : _fail(at);
    p.opt('breast', month);
    p.opt('discharge', month);
    p.opt('hair', _bool);
    p.opt('spurt', _bool);
    p.opt('motherAge', _int(7, 20));
    p.opt('ready', _each(ReadyId.values));
    return p.out;
  });
  r.opt('pregView', (x, f) {
    final p = _Reader(x, f);
    p.req('baby', _bool);
    p.req('sizes', _bool);
    p.req('food', _bool);
    p.req('week', _bool);
    return p.out;
  });
  r.opt('birthPlan', _list(_text(20, 1), 20));
  r.opt('contra', _contra(today));
  return Profile.fromJson(upgradeProfile(r.out));
});

Result<Period> validatePeriod(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _Reader(v, path);
  r.req('id', _id);
  r.req('profileId', _id);
  final start = r.req('start', _date(today));
  final end = r.opt('end', _date(today));
  final through = r.opt('bleedThrough', _date(today));
  r.opt('excludeCycle', _bool);
  if (end != null && (end.compareTo(start) < 0 || diffDays(end, start) >= 30)) _fail(r.at('end'));
  if (through != null && through.compareTo(start) < 0) _fail(r.at('bleedThrough'));
  return Period.fromJson(r.out);
});

Result<DayLog> validateDayLog(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _Reader(v, path);
  r.req('id', _id);
  r.req('profileId', _id);
  r.req('date', _date(today));
  r.opt('flow', _wired(Flow.values));
  r.opt('soaking', _bool);
  r.opt('pain', _oneOf(const [0, 1, 2, 3]));
  r.req('symptoms', _each(SymptomId.values));
  r.req('moods', _each(MoodId.values));
  r.opt('sleepH', _num(Limits.sleepH));
  r.opt('tempC', _num(Limits.tempC));
  r.opt('weightKg', _num(Limits.weightKg));
  r.opt('intimacy', _wired(Intimacy.values));
  r.opt('leave', _wired(Leave.values));
  r.opt('sex', (x, f) {
    final s = _Reader(x, f);
    s.opt('by', _each(SexBy.values));
    s.opt('broke', _bool);
    return s.out;
  });
  r.opt('ec', _wired(EcKind.values));
  r.opt('effects', _each(EffectId.values));
  r.opt('note', _text(Limits.note));
  r.opt('energy', _oneOf(const [1, 2, 3]));
  r.opt('custom', _list(_text(Limits.name, 1), 20));
  r.opt('mucus', _wired(Mucus.values));
  r.opt('basal', _bool);
  r.req(
    'doses',
    _list((x, f) {
      final d = _Reader(x, f);
      d.req('itemId', _id);
      d.req('time', _time);
      d.opt('at', _time);
      d.opt('used', _bool);
      d.opt('skipped', _bool);
      return d.out;
    }, 100),
  );
  return DayLog.fromJson(r.out);
});

Result<KitItem> validateKitItem(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _Reader(v, path);
  r.req('id', _id);
  r.req('profileId', _id);
  r.req('kind', _wired(ItemKind.values));
  r.req('name', _text(Limits.name, 1));
  r.opt('dose', _text(Limits.name));
  r.req('times', _list(_time, 12));
  final when = r.opt('when', _wired(Schedule.values));
  final pack = r.opt('pack', (x, f) {
    final p = _Reader(x, f);
    p.req('type', _wired(PackType.values));
    p.opt('inactive', _oneOf(const [0, 2, 4, 7]));
    return p.out;
  });
  r.opt('days', _list(_int(0, 6), 7));
  r.opt('every', _int(2, 90));
  final start = r.opt('start', _date(_yearsOn(today, 5, '-12-31')));
  r.opt('end', _date(_yearsOn(today, 5, '-12-31')));
  r.opt('food', _wired(FoodTiming.values));
  r.opt('for', _wired(Purpose.values));
  r.opt('forText', _text(Limits.name, 1));
  r.opt('prescriber', _text(Limits.place, 1));
  r.opt('stock', _int(0, 100000));
  r.opt('lowAt', _int(0, 100000));
  r.opt('archived', _bool);
  if (when == Schedule.pack.name && pack == null) _fail(r.at('pack'));
  if (when == Schedule.pack.name && start == null) _fail(r.at('start'));
  return KitItem.fromJson(r.out);
});

Result<Purchase> validatePurchase(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _Reader(v, path);
  r.req('id', _id);
  r.req('profileId', _id);
  r.req('date', _date(today));
  r.req('label', _text(Limits.name, 1));
  r.req('paise', _int(0, 1000000000));
  return Purchase.fromJson(r.out);
});

Result<Plan> validatePlan(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _Reader(v, path);
  final max = _yearsOn(today, 5, '-12-31');
  r.req('id', _id);
  r.req('profileId', _id);
  r.req('title', _text(Limits.name, 1));
  final start = r.req('start', _date(max));
  final end = r.req('end', _date(max));
  r.req('kind', _wired(PlanKind.values));
  r.opt('family', _bool);
  r.opt('slot', _wired(PlanSlot.values));
  r.opt('done', _bool);
  if (end.compareTo(start) < 0) _fail(r.at('end'));
  return Plan.fromJson(r.out);
});

Result<Prefs> validatePrefs(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _Reader(v, path);
  r.req('lang', _wired(Lang.values));
  r.req('theme', _wired(ThemePref.values));
  r.req('discreet', _bool);
  r.req('weekStart', _oneOf(const [0, 1]));
  r.req('tempUnit', _wired(TempUnit.values));
  r.req('autoLockMin', _oneOf(const [0, 1, 5]));
  r.opt('activeProfileId', _id);
  r.opt('lastBackupAt', _timestamp);
  r.opt('checkInAuto', _bool);
  r.req('onboarded', _bool);
  return Prefs.fromJson(r.out);
});

final _level = _oneOf(const [0, 1, 2]);

Result<CheckIn> validateCheckIn(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _Reader(v, path);
  r.req('id', _id);
  r.req('profileId', _id);
  final weekStart = r.req('weekStart', _date(today));
  r.req('signs', (x, f) {
    final s = _Reader(x, f);
    for (final k in SignId.values) {
      s.opt(wireOf(k), _level);
    }
    return s.out;
  });
  r.opt('sleepy', _level);
  r.req('meals', _each(MealHabit.values));
  r.opt('otherMin', _num(Limits.otherMin, integer: true));
  r.opt('strengthDays', _int(0, 7));
  r.opt('waistCm', _num(Limits.waistCm));
  if (weekday(weekStart) != 1) _fail(r.at('weekStart'));
  return CheckIn.fromJson(r.out);
});

Result<RoutineItem> validateRoutineItem(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _Reader(v, path);
  r.req('id', _id);
  r.req('profileId', _id);
  r.req('kind', _wired(RoutineKind.values));
  r.opt('name', _text(Limits.name, 1));
  r.req('repeat', _bool);
  r.req<Object>('show', (x, f) => x is List ? _list(_int(0, 6), 7)(x, f) : _oneOf(const ['daily', 'period'])(x, f));
  r.req('order', _int(0, 10000));
  r.opt('supplyId', _id);
  r.opt('archived', _bool);
  return RoutineItem.fromJson(r.out);
});

Result<RoutineTick> validateRoutineTick(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _Reader(v, path);
  r.req('id', _id);
  r.req('profileId', _id);
  r.req('itemId', _id);
  r.req('date', _date(today));
  r.req('time', _time);
  r.opt('minutes', _num(Limits.tickMinutes, integer: true));
  r.opt('meal', _wired(MealId.values));
  r.opt('note', _text(Limits.tickNote));
  r.opt('used', _bool);
  r.opt('product', _wired(ProductId.values));
  r.opt('supplyId', _id);
  r.opt('out', _bool);
  r.opt('amountMl', _int(0, 100));
  return RoutineTick.fromJson(r.out);
});

/// A record that belongs to a profile.
_Reader _owned(Object? v, String path) => _Reader(v, path)
  ..req('id', _id)
  ..req('profileId', _id);

final _long = _text(Limits.note);

Result<MovementNote> validateMovement(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _owned(v, path);
  r.req('date', _date(today));
  r.req('time', _time);
  r.req('minutes', _num(Limits.tickMinutes, integer: true));
  r.req('taps', _num(Limits.taps, integer: true));
  r.opt('note', _text(Limits.tickNote));
  return MovementNote.fromJson(r.out);
});

Result<TighteningRun> validateTightening(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _owned(v, path);
  // The last millisecond a JavaScript date can hold.
  final at = _int(0, 8.64e15);
  num previous = 0;
  r.req('date', _date(today));
  r.req(
    'rows',
    _list((x, f) {
      final row = _Reader(x, f);
      final s = row.req('s', at);
      final e = row.opt('e', at);
      if (s < previous) _fail('$f.s');
      if (e != null && e < s) _fail('$f.e');
      previous = s;
      return row.out;
    }, Limits.rows),
  );
  r.opt('alert', _wired(RunAlert.values));
  return TighteningRun.fromJson(r.out);
});

final _phonePattern = RegExp(r'^[+0-9 ()-]{3,20}$');

Result<Contact> validateContact(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _owned(v, path);
  r.req('name', _text(Limits.place, 1));
  r.opt('phone', (x, f) => x is String && _phonePattern.hasMatch(x) ? x : _fail(f));
  r.opt('place', _text(Limits.place));
  r.opt('note', _long);
  r.req('role', _wired(ContactRole.values));
  return Contact.fromJson(r.out);
});

Result<Visit> validateVisit(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _owned(v, path);
  r.req('date', _date(today));
  r.opt('doctor', _text(Limits.place));
  r.opt('place', _text(Limits.place));
  r.opt('reason', _text(Limits.reason));
  r.opt('said', _long);
  r.req(
    'tests',
    _list((x, f) {
      final t = _Reader(x, f);
      t.req('name', _text(Limits.tickNote, 1));
      t.req('done', _bool);
      t.opt('note', _text(Limits.tickNote));
      return t.out;
    }, Limits.tests),
  );
  r.opt('planId', _id);
  return Visit.fromJson(r.out);
});

Result<AshaEntry> validateAshaEntry(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _owned(v, path);
  r.req('date', _date(today));
  r.opt('contactId', _id);
  r.req('type', _wired(AshaType.values));
  r.opt('told', _long);
  r.opt('advised', _long);
  r.opt('informed', _bool);
  r.opt('planId', _id);
  return AshaEntry.fromJson(r.out);
});

Result<AskItem> validateAsk(Object? v, ISODate today, [String path = '']) => _wrap(() {
  final r = _owned(v, path);
  r.req('list', _wired(AskList.values));
  r.req('text', _text(Limits.tickNote, 1));
  r.req('done', _bool);
  r.req('order', _int(0, 10000));
  return AskItem.fromJson(r.out);
});
