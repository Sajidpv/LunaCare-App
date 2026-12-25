/// Port of tests/unit/i18n.test.ts, and: every key the code asks for exists.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Safety and medical wording stays plain even in discreet mode.
final _keepsPlain = RegExp(
  r'^(family\.|preg\.|first\.|flag\.|about\.|doc\.|food\.|move\.|signs\.|privacy\.|flow\.|log\.soaking|pg\.|wk\.|care\.|med\.forText|cup\.|peri\.|body\.|symptom\.alias\.|stage\.|fertile\.caution|share\.text$|kit\.period|set\.(typicalPeriod|hormonal)|install\.|contra\.|ec\.|sex\.|effect\.|rule\.|chance\.no\.|log\.askBleed|about\.worried)',
);
final _periodWords = RegExp(r'period|\bflow\b|bleeding|പീരിയഡ്|ആർത്തവ|രക്തസ്രാവ|ഫ്ലോ', caseSensitive: false);

void main() {
  Map<String, String> read(String lang) => (jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map).cast();
  final en = read('en');
  final ml = read('ml');
  String holes(String s) => (RegExp(r'\{\w+\}').allMatches(s).map((m) => m[0]!).toList()..sort()).join();

  test('the same keys, no empty words, the same placeholders', () {
    expect(ml.keys.toSet(), en.keys.toSet());
    for (final key in en.keys) {
      expect(en[key]!.trim(), isNotEmpty, reason: key);
      expect(ml[key]!.trim(), isNotEmpty, reason: key);
      expect(holes(ml[key]!), holes(en[key]!), reason: key);
    }
  });

  test('discreet words name no period, and every label that does has them', () {
    for (final words in [en, ml]) {
      words.forEach((key, value) {
        if (key.startsWith('discreet.')) expect(value.replaceAll(RegExp(r'\{\w+\}'), ''), isNot(contains(_periodWords)), reason: key);
      });
    }
    expect(
      en.keys.where(
        (k) =>
            !k.startsWith('discreet.') &&
            !_keepsPlain.hasMatch(k) &&
            (_periodWords.hasMatch(en[k]!) || _periodWords.hasMatch(ml[k]!)) &&
            !en.containsKey('discreet.$k'),
      ),
      isEmpty,
    );
  });

  test('no diet, weight-loss, cure or streak wording', () {
    final banned = RegExp(
      r'calorie|\bbmi\b|weight[- ]loss|lose weight|fasting|supplement|\bcure|streak|missed|കലോറി|ഭാരം കുറ|ഉപവാസം|സപ്ലിമെന്റ്',
      caseSensitive: false,
    );
    for (final key in en.keys) {
      String text(String s) => key.startsWith('pack.') ? s.replaceAll('missed', '') : s.replaceAll(RegExp('missed period', caseSensitive: false), '');
      expect(text(en[key]!), isNot(contains(banned)), reason: key);
      expect(ml[key], isNot(contains(banned)), reason: key);
    }
  });

  test('every key written in the code exists', () {
    final used = RegExp(r"""\bt\(\s*'([\w.]+)'""");
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in used.allMatches(f.readAsStringSync().replaceAll(RegExp(r'^\s*//.*$', multiLine: true), ''))) {
        expect(en, contains(m[1]), reason: f.path);
      }
    }
  });
}
