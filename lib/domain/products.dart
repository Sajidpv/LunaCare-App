/// What she uses on period days (SPEC-CUP). Pure logic. Port of src/lib/products.ts.
library;

import '../core/dates.dart';
import '../core/sort.dart';
import 'age.dart';
import 'cycle/common.dart';
import 'cycle/flags.dart';
import 'models.dart';

enum CupMode { neutral, off, full }

/// First match wins. A birth date always beats the 18+ answer.
CupMode cupMode(Profile profile, ISODate today) {
  final said = profile.products?.adult;
  if (profile.stage == Stage.firstPeriods || isMinor(profile, today) || (profile.birthYear == null && said == false)) return CupMode.neutral;
  if (profile.stage == Stage.pregnant) return CupMode.off;
  return profile.birthYear == null && said != true ? CupMode.neutral : CupMode.full;
}

/// All conditions of the "Thinking of trying a cup?" card.
bool cupCard(AppData data, Profile profile, ISODate today) {
  final using = profile.products?.using ?? const <ProductId>[];
  if (cupMode(profile, today) != CupMode.full || !using.contains(ProductId.pad) || using.contains(ProductId.cup)) return false;
  final periods = byStart(data.periods.where((p) => p.profileId == profile.id));
  final end = periods.lastOrNull?.end;
  if (periods.length < 2 || end == null) return false;
  final since = diffDays(today, end);
  if (since < 1 || since > 7) return false;
  if (profile.pastPregnancies.any((p) => diffDays(today, p.to) < 42)) return false;
  if (visibleFlags(flags(profile, data.periods, data.logs, today), profile.dismissed).isNotEmpty) return false;
  final dismissed = profile.dismissed['cupCard'];
  if (dismissed == 'never') return false;
  if (dismissed == null || dismissed.isEmpty) return true;
  // 'later:YYYY-MM-DD'. Anything else never comes back, as in the web app.
  final from = dismissed.length > 6 ? dismissed.substring(6) : '';
  return isISODate(from) && diffDays(today, from) >= 180;
}

/// "Not now": 180 days the first time, for good the second.
Profile cupLater(Profile profile, ISODate today) =>
    profile.copyWith(dismissed: {...profile.dismissed, 'cupCard': (profile.dismissed['cupCard']?.isNotEmpty ?? false) ? 'never' : 'later:$today'});

/// The change entries of one profile, newest first.
List<RoutineTick> changes(AppData data, String profileId) {
  final items = {
    for (final r in data.routines)
      if (r.profileId == profileId && r.kind == RoutineKind.change) r.id,
  };
  return stableSorted(data.ticks.where((t) => t.profileId == profileId && items.contains(t.itemId)), (a, b) {
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : b.time.compareTo(a.time);
  });
}

int _minutes(String time) => int.parse(time.substring(0, 2)) * 60 + int.parse(time.substring(3));

/// Minutes from a local date and time to now, across midnight.
int minutesSince(RoutineTick tick, ISODate today, String now) => diffDays(today, tick.date) * 1440 + _minutes(now) - _minutes(tick.time);

const limitH = {ProductId.tampon: 8, ProductId.cup: 12};

typedef Inside = ({RoutineTick tick, ProductId product, int minutes, bool over});

/// The cup or tampon last logged as in, or null. Older than 48 h is not followed.
Inside? inside(AppData data, Profile profile, ISODate today, String now) {
  if (profile.stage == Stage.pregnant) return null;
  final mine = changes(data, profile.id);
  // The newest entry of each decides for that one, so a later pad does not hide a cup still in.
  final open = <Inside>[];
  for (final product in const [ProductId.cup, ProductId.tampon]) {
    final tick = mine.where((t) => t.product == product).firstOrNull;
    if (tick == null || (tick.out ?? false)) continue;
    final m = minutesSince(tick, today, now);
    if (m >= 0 && m < 48 * 60) open.add((tick: tick, product: product, minutes: m, over: m >= limitH[product]! * 60));
  }
  return stableSorted(open, (a, b) {
    final over = (b.over ? 1 : 0) - (a.over ? 1 : 0);
    return over != 0 ? over : a.minutes - b.minutes;
  }).firstOrNull;
}

/// From the day a period ends until it is marked done or the next one starts.
bool boilDue(AppData data, Profile profile, ISODate today) {
  if (!(profile.products?.using.contains(ProductId.cup) ?? false)) return false;
  final last = byStart(data.periods.where((p) => p.profileId == profile.id && p.start.compareTo(today) <= 0)).lastOrNull;
  final end = last?.end;
  if (end == null || end.compareTo(today) > 0) return false;
  final boiled = profile.products!.cup?.boiledOn;
  return boiled == null || boiled.isEmpty || boiled.compareTo(end) < 0;
}

/// Shown from 30 days before the date she entered.
bool replaceSoon(ISODate? date, ISODate today) => date != null && date.isNotEmpty && today.compareTo(addDays(date, -30)) >= 0;

/// The order of the buttons when there are several: last used first.
List<ProductId> lastUsedFirst(AppData data, Profile profile) {
  final using = profile.products?.using ?? const <ProductId>[];
  final used = [
    for (final t in changes(data, profile.id))
      if (t.product != null && using.contains(t.product)) t.product!,
  ];
  return <ProductId>{...used, ...using}.toList();
}
