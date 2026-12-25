/// Words. One JSON file per language in assets/i18n, copied from the web app by
/// tool/gen_from_next.mjs (never edit them by hand; new keys go in tool/extra_strings.json).
///
/// In a widget: `context.t('today.started', {'date': '2 May'})`.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';

typedef Params = Map<String, Object>;

/// `t` as a value, for code outside widgets (view models, summaries).
typedef Translate = String Function(String key, [Params params]);

final _hole = RegExp(r'\{(\w+)\}');

class Strings {
  const Strings._(this.lang, this._words, {required this.discreet});

  static final Map<Lang, Map<String, String>> _loaded = {};
  static bool isLoaded(Lang lang) => _loaded.containsKey(lang);

  /// Reads a language once. The old language stays on screen until this is done.
  static Future<void> load(Lang lang, [AssetBundle? bundle]) async {
    if (isLoaded(lang)) return;
    final text = await (bundle ?? rootBundle).loadString('assets/i18n/${lang.name}.json', cache: false);
    _loaded[lang] = (jsonDecode(text) as Map).cast<String, String>();
  }

  static Strings of(Lang lang, {bool discreet = false}) => Strings._(lang, _loaded[lang] ?? const {}, discreet: discreet);

  final Lang lang;
  final Map<String, String> _words;
  final bool discreet;

  bool has(String key) => _words.containsKey(key);

  /// In discreet mode `discreet.<key>` is used where there is one.
  String t(String key, [Params params = const {}]) {
    final source = (discreet ? _words['discreet.$key'] : null) ?? _words[key];
    assert(source != null, 'No words for "$key"');
    if (params.isEmpty) return source ?? '';
    return (source ?? '').replaceAllMapped(_hole, (m) => params.containsKey(m[1]) ? '${params[m[1]]}' : m[0]!);
  }
}

class StringsScope extends InheritedWidget {
  const StringsScope({super.key, required this.strings, required super.child});
  final Strings strings;

  @override
  bool updateShouldNotify(StringsScope old) => old.strings.lang != strings.lang || old.strings.discreet != strings.discreet;
}

extension StringsContext on BuildContext {
  Strings get strings => dependOnInheritedWidgetOfExactType<StringsScope>()!.strings;
  String t(String key, [Params params = const {}]) => strings.t(key, params);
  Lang get lang => strings.lang;
}
