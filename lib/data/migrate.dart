/// Schema steps on raw JSON. Port of src/lib/migrate.ts; shared by the database and import.
library;

import '../domain/models.dart';

const schemaVersion = 1;

typedef Migration = AppData Function(AppData data);

/// `migrations[n]` turns schema n into n + 1.
const Map<int, Migration> migrations = {};

AppData migrate(AppData data, int from, {int to = schemaVersion, Map<int, Migration> table = migrations}) {
  var result = data;
  for (var v = from; v < to; v++) {
    final step = table[v];
    if (step == null) throw StateError('No migration from schema $v');
    result = step(result);
  }
  return result;
}

/// Profiles saved before the product list had one `product`. "other" is not guessed.
/// Works on stored JSON, because [Profile] no longer has the old field.
Map<String, Object?> upgradeProfile(Map<String, Object?> p) {
  final product = p['product'];
  if (product == null) return p;
  final using = switch (product) {
    'both' => ['pad', 'cup'],
    'pad' || 'cup' => [product],
    _ => <Object?>[],
  };
  final dismissed = (p['dismissed'] as Map?)?.cast<String, Object?>() ?? {};
  final cup = dismissed['cup'];
  return {
    ...p,
    'dismissed': cup != null && cup != '' ? {...dismissed, 'cupCard': 'never'} : dismissed,
    'products': p['products'] ?? {'using': using},
  }..remove('product');
}
