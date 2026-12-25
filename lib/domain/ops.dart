/// Changes to her data as values: rules return them, the store saves them together.
library;

import 'models.dart';

/// One change to one record.
sealed class Op {
  const Op(this.kind);
  final Kind kind;
  String get id;
}

class Put extends Op {
  const Put._(super.kind, this.value);

  /// The table is found from the type of [value].
  factory Put(Entry value) => Put._(kindOf(value), value);
  final Entry value;
  @override
  String get id => value.id;
}

class Remove extends Op {
  const Remove(super.kind, this.id);
  @override
  final String id;
}

Kind kindOf(Entry value) => switch (value) {
  Profile() => Kind.profiles,
  Period() => Kind.periods,
  DayLog() => Kind.logs,
  KitItem() => Kind.items,
  Purchase() => Kind.purchases,
  Plan() => Kind.plans,
  CheckIn() => Kind.checkins,
  RoutineItem() => Kind.routines,
  RoutineTick() => Kind.ticks,
  MovementNote() => Kind.movements,
  TighteningRun() => Kind.tightenings,
  Contact() => Kind.contacts,
  Visit() => Kind.visits,
  AshaEntry() => Kind.ashaLog,
  AskItem() => Kind.asks,
  _ => throw ArgumentError('Not stored: ${value.runtimeType}'),
};

/// Pure: [data] with [ops] done in order.
AppData applyOps(AppData data, List<Op> ops) {
  final changed = <Kind, List<Entry>>{};
  for (final op in ops) {
    final list = changed[op.kind] ??= [...data.of(op.kind)];
    final index = list.indexWhere((x) => x.id == op.id);
    switch (op) {
      case Put(:final value):
        index >= 0 ? list[index] = value : list.add(value);
      case Remove():
        if (index >= 0) list.removeAt(index);
    }
  }
  return AppData.fromLists((k) => changed[k] ?? data.of(k));
}

/// Every record of [data], as puts.
List<Put> putAll(AppData data) => [
  for (final k in Kind.values)
    for (final v in data.of(k)) Put._(k, v),
];
