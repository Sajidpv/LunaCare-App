/// The four check-ups as calendar windows from the first day of the last period.
/// Port of src/lib/pregnancy/checks.ts.
library;

import 'package:equatable/equatable.dart';

import '../../core/dates.dart';
import '../../core/sort.dart';
import '../models.dart';

/// `VISITS` in the web app: days from the first day of the last period.
const checkVisits = <({PlanSlot slot, int from, int to})>[
  (slot: PlanSlot.v1, from: 0, to: 84),
  (slot: PlanSlot.v2, from: 98, to: 182),
  (slot: PlanSlot.v3, from: 196, to: 238),
  (slot: PlanSlot.v4, from: 252, to: 280),
];

/// The things of the birth plan, as `Profile.birthPlan` stores them.
const birthItems = ['place', 'backup', 'transport', 'companion', 'blood', 'money', 'records', 'children', 'phones'];

class CheckWindow extends Equatable {
  const CheckWindow({required this.slot, required this.from, required this.to, this.plan, required this.passed});
  final PlanSlot slot;
  final ISODate from;
  final ISODate to;
  final Plan? plan;
  final bool passed;

  @override
  List<Object?> get props => [slot, from, to, plan, passed];
}

List<CheckWindow> checkWindows(ISODate lmp, List<Plan> plans, ISODate today) => [
  for (final v in checkVisits) _window(lmp, plans, today, v.slot, addDays(lmp, v.from), addDays(lmp, v.to)),
];

CheckWindow _window(ISODate lmp, List<Plan> plans, ISODate today, PlanSlot slot, ISODate from, ISODate to) {
  // Only one added for this pregnancy: an older one is left out.
  final plan = stableSorted(plans.where((p) => p.slot == slot && p.start.compareTo(lmp) >= 0), (a, b) => a.start.compareTo(b.start)).lastOrNull;
  return CheckWindow(slot: slot, from: from, to: to, plan: plan, passed: plan == null && today.compareTo(to) > 0);
}
