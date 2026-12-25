/// Rules of PORT_PLAN.md that a reader would otherwise have to remember.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final files = {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.dart')) f.path: f.readAsStringSync(),
  };
  // Comments may name what the code may not use.
  String code(String s) => s.replaceAll(RegExp(r'^\s*//.*$', multiLine: true), '');
  void none(Pattern pattern, {bool Function(String path)? where}) {
    final hits = [
      for (final e in files.entries)
        if ((where?.call(e.key) ?? true) && code(e.value).contains(pattern)) e.key,
    ];
    expect(hits, isEmpty, reason: '$pattern');
  }

  test('no setState', () => none(RegExp(r'\bsetState\(')));
  test('Material and Cupertino come from their own packages', () => none(RegExp('package:flutter/(material|cupertino).dart')));
  test(
    'the domain is pure Dart',
    () => none(RegExp("import 'package:(flutter|material_ui|web|sqflite)|/(ui|app|data|features|platform)/"), where: (p) => p.contains('/domain/')),
  );
  test(
    'view models know no widgets and no words',
    () => none(RegExp('BuildContext|material_ui|widgets.dart|Strings'), where: (p) => p.endsWith('_view_model.dart')),
  );
  test('features do not open the database', () => none('data/db/', where: (p) => p.contains('/features/')));
  test('colours come from tokens', () => none(RegExp(r'Color\(0x|Color\.fromRGBO|Colors\.(?!transparent)'), where: (p) => p.contains('/features/')));
  test('times come from Motion', () => none(RegExp(r'duration: (const )?Duration\((milli)?seconds'), where: (p) => p.contains('/features/')));
  test(
    'pages are opened with context.open and context.back',
    () => none(RegExp(r'context\.(push|pushReplacement|goNamed)\('), where: (p) => p.contains('/features/')),
  );
  test(
    'nothing but the platform folder touches the browser',
    () => none(RegExp('package:web/|dart:js_interop\''), where: (p) => !p.contains('/platform/') && !p.endsWith('web_db.dart')),
  );

  test('nothing is left to be ported', () => none('PortPending'));
}
