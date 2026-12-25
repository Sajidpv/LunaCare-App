/// The checks on the words themselves, from the contra, ux, modes, pregcare and products
/// tests of the web app. word_keys.json says which keys came from which of its files.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _read(String path) => (jsonDecode(File(path).readAsStringSync()) as Map).cast();

final _words = {
  for (final lang in ['en', 'ml']) lang: _read('assets/i18n/$lang.json'),
};
final _keys = _read('test/domain/d4/word_keys.json');

/// Every `(key, value)` of these files of the web app, in [langs].
Iterable<(String, String)> from(List<String> files, [List<String> langs = const ['en', 'ml']]) sync* {
  for (final file in files) {
    for (final lang in langs) {
      final keys = ((_keys[file]! as Map)[lang] as List).cast<String>();
      expect(keys, isNotEmpty, reason: '$lang-$file');
      for (final key in keys) {
        yield ('$lang $key', _words[lang]![key]! as String);
      }
    }
  }
}

RegExp _anyCase(String source) => RegExp(source, caseSensitive: false);

void none(RegExp banned, Iterable<(String, String)> words, {bool Function(String key)? where}) {
  for (final (key, value) in words) {
    if (where != null && !where(key.substring(3))) continue;
    expect(value, isNot(matches(banned)), reason: key);
  }
}

void main() {
  test('contraception never calls anything safe, protected or guaranteed, and names no dose', () {
    none(_anyCase(r'\bsafe|\bprotected\b|guarantee|സുരക്ഷിത|\d\s?(mg|mcg|µg|ml)\b|tablets? (daily|a day)'), from(['contra']));
  });

  test('the missed-pill advice gives no number', () {
    none(RegExp(r'\d'), from(['mode']).where((w) => w.$1.endsWith(' pack.missed')));
  });

  test('another product is never called dirty or harmful', () {
    none(_anyCase('dirty|hygiene problem|harmful'), from(['cup', 'prod'], ['en']));
  });

  test('nobody is called healthy or normal', () {
    none(_anyCase(r'\bhealthy\b|\bnormal\b|ആരോഗ്യവതി|സാധാരണ നില'), from(['ux', 'guide', 'chart']), where: (key) => RegExp(r'health\.|rule\.').hasMatch(key));
  });

  test('pregnancy screens have no sex, reassurance, calorie, weight or celebration words', () {
    final banned = _anyCase(
      r'\bboy|\bgirl|gender|\bsex\b|\bnormal\b|false labour|kcal|calorie|\bbmi\b|\bkg\b|missed|congratulations|paracetamol|ibuprofen|folic|ആൺകുഞ്ഞ്|പെൺകുഞ്ഞ്|ലിംഗ|അഭിനന്ദന|കലോറി|സാധാരണമാണ് ഈ എണ്ണം',
    );
    final words = from(['preg', 'weeks']).toList();
    none(banned, words);
    none(_anyCase(r'\bmg\b'), words, where: (key) => key != 'pg.caffeine');
  });

  test('discreet labels keep pregnancy, ASHA and doctor words out', () {
    none(_anyCase('pregnan|baby|kick|labour|asha|doctor|ഗർഭ|കുഞ്ഞ|പ്രസവ|ആശാ|ആശയ|ഡോക്ടർ'), from(['preg', 'care']), where: (key) => key.startsWith('discreet.'));
  });

  test('no stray backslashes', () {
    for (final (key, value) in from(['preg', 'weeks', 'care'])) {
      expect(value, isNot(contains(r'\')), reason: key);
    }
  });
}
