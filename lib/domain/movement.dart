/// Weekly plans, Monday first. Written for this app, not taken from the guideline.
/// Port of src/lib/movement.ts. LEVELS is [PlanLevel.values].
library;

import 'package:equatable/equatable.dart';

import 'models.dart';

enum PlanId { walk10, walk30, strength1, strength3, cycle40, restStretch, walkDance15, badminton50, rest, restYoga }

class PlanDay extends Equatable {
  const PlanDay(this.id, this.minutes, {this.strength = false});

  final PlanId id;

  /// 0 = rest day.
  final int minutes;
  final bool strength;

  @override
  List<Object?> get props => [id, minutes, strength];
}

const Map<PlanLevel, List<PlanDay>> plans = {
  PlanLevel.beginner: [
    PlanDay(PlanId.walk10, 10),
    PlanDay(PlanId.strength1, 10, strength: true),
    PlanDay(PlanId.walk10, 10),
    PlanDay(PlanId.restStretch, 0),
    PlanDay(PlanId.strength1, 10, strength: true),
    PlanDay(PlanId.walkDance15, 15),
    PlanDay(PlanId.rest, 0),
  ],
  PlanLevel.regular: [
    PlanDay(PlanId.walk30, 30),
    PlanDay(PlanId.strength3, 20, strength: true),
    PlanDay(PlanId.cycle40, 40),
    PlanDay(PlanId.walk30, 30),
    PlanDay(PlanId.strength3, 20, strength: true),
    PlanDay(PlanId.badminton50, 50),
    PlanDay(PlanId.restYoga, 0),
  ],
};

int aerobicMinutes(PlanLevel level) => plans[level]!.fold(0, (sum, d) => sum + (d.strength ? 0 : d.minutes));
