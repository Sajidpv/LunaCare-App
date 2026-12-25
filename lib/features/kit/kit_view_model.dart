/// What Kit shows, and the choices of the medicine form. Port of the reading and saving parts
/// of src/app/kit/page.tsx. No words here: the view says them.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/session.dart';
import '../../app/view_model.dart';
import '../../core/dates.dart';
import '../../core/ids.dart';
import '../../core/sort.dart';
import '../../domain/cycle/estimate.dart';
import '../../domain/daily.dart';
import '../../domain/kit.dart';
import '../../domain/models.dart';
import '../../domain/ops.dart';

class KitState extends Equatable {
  const KitState({
    required this.doses,
    required this.asNeeded,
    required this.medicines,
    required this.supplies,
    required this.low,
    required this.hasPack,
    required this.pregnant,
    required this.nextFrom,
    required this.totals,
    required this.hasPurchases,
    required this.thisMonth,
  });

  /// Today's doses.
  final List<DoseRow> doses;

  /// Medicines taken when needed that have not ended.
  final List<KitItem> asNeeded;
  final List<KitItem> medicines;
  final List<KitItem> supplies;

  /// Medicines and supplies running low.
  final List<KitItem> low;
  final bool hasPack;
  final bool pregnant;

  /// The first day the next period could start, when that is still to come.
  final ISODate? nextFrom;

  /// Spent in each of the last six months, oldest first.
  final List<({String month, int paise})> totals;
  final bool hasPurchases;

  /// Newest first.
  final List<Purchase> thisMonth;

  @override
  List<Object?> get props => [doses, asNeeded, medicines, supplies, low, hasPack, pregnant, nextFrom, totals, hasPurchases, thisMonth];
}

KitState _read(AppSession s) {
  final AppSession(:data, :profile, :today) = s;
  final mine = data.items.where((i) => i.profileId == profile.id && !(i.archived ?? false)).toList();
  final next = profile.stage == Stage.pregnant ? null : forecast(estimate(s.periods.toList(), profile), today)?.windows.firstOrNull;
  final purchases = data.purchases.where((p) => p.profileId == profile.id).toList();
  return KitState(
    doses: itemsFor(data, profile, today, today).whereType<DoseRow>().toList(),
    asNeeded: [
      for (final i in mine)
        if (i.when == Schedule.asNeeded && (i.end == null || i.end!.compareTo(today) >= 0)) i,
    ],
    medicines: [
      for (final i in mine)
        if (i.kind == ItemKind.medicine) i,
    ],
    supplies: [
      for (final i in mine)
        if (i.kind == ItemKind.supply) i,
    ],
    low: mine.where(isLow).toList(),
    hasPack: mine.any((i) => i.when == Schedule.pack),
    pregnant: profile.stage == Stage.pregnant,
    nextFrom: next != null && next.from.compareTo(today) > 0 ? next.from : null,
    totals: monthTotals(purchases, today),
    hasPurchases: purchases.isNotEmpty,
    thisMonth: stableSorted(purchases.where((p) => p.date.startsWith(today.substring(0, 7))), (a, b) => b.date.compareTo(a.date)),
  );
}

class KitViewModel extends SessionViewModel<KitState> {
  KitViewModel(SessionCubit session) : super(session, _read);

  List<Op> stockOps(KitItem item, int by) {
    final left = (item.stock ?? 0) + by;
    return [Put(item.copyWith(stock: () => left < 0 ? 0 : left))];
  }

  /// Ticks a dose, or takes the tick away.
  List<Op> toggleOps(DoseRow d, {String? now}) => setDose(session.data, d.medicine, session.today, d.time, d.taken ? null : now ?? timeLocal(), newId);

  List<Op> skipOps(DoseRow d, {String? now}) => setDose(session.data, d.medicine, session.today, d.time, now ?? timeLocal(), newId, skipped: true);

  List<Op> tookNowOps(KitItem item, {String? now}) {
    final time = now ?? timeLocal();
    return setDose(session.data, item, session.today, time, time, newId);
  }
}

/// A whole number she typed, within reason, or null.
int? countOf(String text) {
  final n = int.tryParse(text.trim());
  return n != null && n >= 0 && n <= 100000 ? n : null;
}

/// The medicine and supply form.
class ItemForm extends Equatable {
  const ItemForm({
    this.name = '',
    this.dose = '',
    this.times = const ['09:00'],
    this.when = Schedule.daily,
    this.days = const [],
    this.every = '2',
    this.start = '',
    this.end = '',
    this.food,
    this.purpose,
    this.forText = '',
    this.prescriber = '',
    this.pack = const Pack(type: PackType.p21),
    this.stock = '',
    this.lowAt = '',
    this.linked = false,
  });

  final String name;
  final String dose;
  final List<String> times;
  final Schedule when;
  final List<int> days;
  final String every;
  final String start;
  final String end;
  final FoodTiming? food;
  final Purpose? purpose;
  final String forText;
  final String prescriber;
  final Pack pack;
  final String stock;
  final String lowAt;

  /// A change entry takes one from this supply.
  final bool linked;

  ItemForm copyWith({
    String? name,
    String? dose,
    List<String>? times,
    Schedule? when,
    List<int>? days,
    String? every,
    String? start,
    String? end,
    FoodTiming? Function()? food,
    Purpose? Function()? purpose,
    String? forText,
    String? prescriber,
    Pack? pack,
    String? stock,
    String? lowAt,
    bool? linked,
  }) => ItemForm(
    name: name ?? this.name,
    dose: dose ?? this.dose,
    times: times ?? this.times,
    when: when ?? this.when,
    days: days ?? this.days,
    every: every ?? this.every,
    start: start ?? this.start,
    end: end ?? this.end,
    food: food == null ? this.food : food(),
    purpose: purpose == null ? this.purpose : purpose(),
    forText: forText ?? this.forText,
    prescriber: prescriber ?? this.prescriber,
    pack: pack ?? this.pack,
    stock: stock ?? this.stock,
    lowAt: lowAt ?? this.lowAt,
    linked: linked ?? this.linked,
  );

  @override
  List<Object?> get props => [name, dose, times, when, days, every, start, end, food, purpose, forText, prescriber, pack, stock, lowAt, linked];

  /// The latest date a schedule may name.
  static ISODate maxDate(ISODate today) => '${int.parse(today.substring(0, 4)) + 5}-12-31';

  bool valid(ItemKind kind, ISODate today) {
    if (name.trim().isEmpty) return false;
    if (kind != ItemKind.medicine) return true;
    final max = maxDate(today);
    final gap = int.tryParse(every) ?? 0;
    return (when == Schedule.asNeeded || times.any((t) => t.isNotEmpty)) &&
        (when != Schedule.weekdays || days.isNotEmpty) &&
        (when != Schedule.interval || (gap >= 2 && gap <= 90)) &&
        (when != Schedule.pack || (start.isNotEmpty && start.compareTo(today) <= 0)) &&
        (start.isEmpty || start.compareTo(max) <= 0) &&
        (end.isEmpty || (end.compareTo(max) <= 0 && end.compareTo(start.isEmpty ? end : start) >= 0));
  }
}

RoutineItem? _changeRoutine(AppData data, String profileId) => data.routines.where((r) => r.profileId == profileId && r.kind == RoutineKind.change).firstOrNull;

class ItemFormViewModel extends Cubit<ItemForm> {
  ItemFormViewModel(AppSession s, {this.item, required this.kind})
    : super(
        ItemForm(
          name: item?.name ?? '',
          dose: item?.dose ?? '',
          times: item == null || item.times.isEmpty ? const ['09:00'] : item.times,
          when: item?.when ?? Schedule.daily,
          days: item?.days ?? const [],
          every: item?.every?.toString() ?? '2',
          start: item?.start ?? '',
          end: item?.end ?? '',
          food: item?.food,
          purpose: item?.purpose,
          forText: item?.forText ?? '',
          prescriber: item?.prescriber ?? '',
          pack: item?.pack ?? const Pack(type: PackType.p21),
          stock: item?.stock?.toString() ?? '',
          lowAt: item?.lowAt?.toString() ?? '',
          linked: item != null && _changeRoutine(s.data, s.profile.id)?.supplyId == item.id,
        ),
      );

  /// Null: a new one.
  final KitItem? item;
  final ItemKind kind;

  void set(ItemForm Function(ItemForm form) change) => emit(change(state));

  /// A contraception pill is a pack; anything else is not.
  void setPurpose(Purpose? p) => emit(
    state.copyWith(
      purpose: () => p,
      when: p == Purpose.contraception
          ? Schedule.pack
          : state.when == Schedule.pack
          ? Schedule.daily
          : state.when,
    ),
  );

  static List<Op> _unlink(RoutineItem? change, String id) => change == null || change.supplyId != id ? const [] : [Put(change.copyWith(supplyId: () => null))];

  /// What saving writes, and the id of a new-style pill pack whose method has to be asked.
  ({List<Op> ops, String? ask, ISODate start}) save(AppSession s) {
    final f = state;
    final medicine = kind == ItemKind.medicine;
    String? text(String v) => v.trim().isEmpty ? null : v.trim();
    String? date(String v) => v.isEmpty ? null : v;
    final value = KitItem(
      id: item?.id ?? newId(),
      profileId: s.profile.id,
      kind: kind,
      name: f.name.trim(),
      times: medicine && f.when != Schedule.asNeeded ? (f.times.where((t) => t.isNotEmpty).toSet().toList()..sort()) : const [],
      when: medicine ? f.when : null,
      dose: medicine ? text(f.dose) : null,
      days: medicine && f.when == Schedule.weekdays ? ([...f.days]..sort()) : null,
      every: medicine && f.when == Schedule.interval ? int.parse(f.every) : null,
      start: !medicine
          ? null
          : f.when == Schedule.interval
          ? date(f.start) ?? s.today
          : date(f.start),
      pack: medicine && f.when == Schedule.pack ? f.pack : null,
      end: medicine ? date(f.end) : null,
      food: medicine ? f.food : null,
      purpose: medicine ? f.purpose : null,
      forText: medicine && f.purpose == Purpose.other ? text(f.forText) : null,
      prescriber: medicine ? text(f.prescriber) : null,
      stock: countOf(f.stock),
      lowAt: countOf(f.lowAt),
    );
    final change = _changeRoutine(s.data, s.profile.id);
    final ops = <Op>[
      Put(value),
      if (!medicine && change != null) ...f.linked ? [Put(change.copyWith(supplyId: () => value.id))] : _unlink(change, value.id),
    ];
    // Asked, never switched on by itself.
    final ask = value.when == Schedule.pack && value.purpose == Purpose.contraception && !(s.profile.contra?.uses.any((u) => u.end == null) ?? false);
    return (ops: ops, ask: ask ? value.id : null, start: date(f.start) ?? s.today);
  }

  /// Removed from the list; what she recorded against it keeps its name.
  List<Op> removeOps(AppSession s) => [Put(item!.copyWith(archived: () => true)), ..._unlink(_changeRoutine(s.data, s.profile.id), item!.id)];
}
