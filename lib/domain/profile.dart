library;

import '../core/ids.dart';
import 'models.dart';

/// Port of src/lib/profile.ts.
Profile newProfile(String name, Stage stage, {DateTime? now}) =>
    Profile(id: newId(), name: name, createdAt: _timestamp((now ?? DateTime.now()).toUtc()), stage: stage, showFertile: stage == Stage.cycling);

/// `Date.toISOString()`: always three digits of milliseconds.
String _timestamp(DateTime utc) => '${utc.toIso8601String().substring(0, 19)}.${utc.millisecond.toString().padLeft(3, '0')}Z';

String timestampNow() => _timestamp(DateTime.now().toUtc());
