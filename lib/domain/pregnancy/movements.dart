/// Movement notes may only raise concern, never lower it.
/// Port of src/lib/pregnancy/movements.ts.
library;

import 'weeks.dart';

enum MovementStage { early, counting, unknown }

/// [ageDays] is null when the dates are missing or invalid.
MovementStage movementStage(int? ageDays) => ageDays == null
    ? MovementStage.unknown
    : ageDays < movementDays
    ? MovementStage.early
    : MovementStage.counting;

enum Usual { yes, no, unsure }

enum MovementStep { counter, contact, saved }

MovementStep afterQuestion(Usual answer) => answer == Usual.yes ? MovementStep.counter : MovementStep.contact;
MovementStep afterFinish(int taps) => taps == 0 ? MovementStep.contact : MovementStep.saved;
