library;

/// Sorted as JavaScript does: equal items keep their order. Dart's own [List.sort] may swap
/// them, so domain code uses this.
List<T> stableSorted<T>(Iterable<T> items, int Function(T a, T b) compare) {
  final indexed = items.indexed.toList()
    ..sort((a, b) {
      final order = compare(a.$2, b.$2);
      return order != 0 ? order : a.$1 - b.$1;
    });
  return [for (final (_, item) in indexed) item];
}
