/// The Latin files are in pubspec.yaml, so they are there for the first frame. The full files,
/// Latin and Malayalam together, are three times as large and are loaded here: before the first
/// frame when Malayalam will be on it, otherwise just after (names and notes may be in
/// Malayalam in the English app too).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract final class FullFonts {
  static Future<void> _family(String name, List<String> files) {
    final loader = FontLoader(name);
    for (final file in files) {
      loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
    }
    return loader.load();
  }

  static final ValueNotifier<bool> _ready = ValueNotifier(false);
  static Future<void>? _loading;

  /// The theme listens and then changes over; the Latin letters are the same in both.
  static ValueListenable<bool> get ready => _ready;

  static Future<void> load() => _loading ??= Future.wait([
    _family('AnekFull', ['AnekFull']),
    _family('BalooFull', ['BalooFull-600', 'BalooFull-700']),
  ]).then((_) => _ready.value = true, onError: (Object _) => _loading = null);
}
