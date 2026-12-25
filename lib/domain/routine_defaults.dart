library;

import 'models.dart';

const _builtIn = [
  (RoutineKind.water, true, RoutineShow.daily),
  (RoutineKind.meal, true, RoutineShow.daily),
  (RoutineKind.change, true, RoutineShow.period),
  (RoutineKind.rest, true, RoutineShow.daily),
  (RoutineKind.exercise, true, RoutineShow.daily),
  (RoutineKind.sleep, false, RoutineShow.daily),
  (RoutineKind.care, false, RoutineShow.daily),
];

/// The list every profile starts with (defaultItems in src/lib/daily.ts).
List<RoutineItem> defaultItems(String profileId, String Function() newId) => [
  for (final (order, (kind, repeat, show)) in _builtIn.indexed)
    RoutineItem(id: newId(), profileId: profileId, order: order, kind: kind, repeat: repeat, show: show),
];
