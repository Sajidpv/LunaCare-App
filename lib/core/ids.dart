import 'dart:math';

final _random = Random.secure();

/// Random id, 32 hex characters. Port of src/lib/id.ts.
String newId() => List.generate(16, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
