import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/routes.dart';
import 'package:lunacare/core/fonts.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/doctor/summary_document.dart';
import 'package:lunacare/features/doctor/summary_html.dart';
import 'package:lunacare/platform/device.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';

const _bad = '<img src=x onerror=alert(1)>"\'&';

class _Printer implements Device {
  String? html;
  @override
  InstallPlace get place => InstallPlace.installed;
  @override
  Future<void> printHtml(String html) async => this.html = html;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

_Printer _printer() {
  final old = Device.instance;
  final fake = _Printer();
  Device.instance = fake;
  addTearDown(() => Device.instance = old);
  return fake;
}

/// Her own words in every place the summary takes them from.
AppData _nasty() => sample().copyWith(
  profiles: [profile.copyWith(name: _bad)],
  logs: [log('2026-10-02').copyWith(note: () => _bad, custom: () => [_bad])],
  items: const [KitItem(id: 'i1', profileId: 'p1', kind: ItemKind.medicine, name: _bad, dose: _bad, times: ['09:00'], when: Schedule.daily, prescriber: _bad)],
  visits: const [Visit(id: 'v1', profileId: 'p1', date: '2026-10-01', place: _bad, reason: _bad, said: _bad, tests: [])],
);

Finder _text(String t) => find.text(t);

void main() {
  test('every name and note is escaped in the printed page', () {
    final html = summaryHtml(const [
      DocTitle(_bad),
      DocHeading(_bad),
      DocText(_bad),
      DocList([_bad]),
      DocTable([_bad], [
        [_bad, _bad],
      ]),
    ], Lang.en);
    expect(html, isNot(contains('<img')));
    expect('&lt;img src=x onerror=alert(1)&gt;&quot;&#39;&amp;'.allMatches(html), hasLength(7));
  });

  testWidgets('prints what she ticked, escaped, in the language she picked', (tester) async {
    final printer = _printer();
    final h = await openApp(tester, location: Routes.doctor, data: _nasty(), size: const Size(360, 3000));
    await h.tap(_text('My name'));
    await h.tap(_text('My notes'));
    await h.tap(_text('Doctor visits').first);
    await h.tap(_text('Print or save as PDF'));
    var html = printer.html!;
    expect(html, contains('<html lang="en">'));
    expect(html, isNot(contains('<img')));
    // Name, symptom, medicine (name, dose, who), note, visit (place, reason, said).
    expect('&lt;img'.allMatches(html).length, 9);
    expect(html, contains('<th scope="col">'));
    await h.tap(_text('മലയാളം'));
    await h.tap(_text('Print or save as PDF'));
    html = printer.html!;
    expect(html, contains('<html lang="ml">'));
    expect(html, contains('ഡോക്ടർ'));
    await h.tap(_text('English'));
    await h.tap(find.textContaining('Leave out the visit'));
    await h.tap(_text('Print or save as PDF'));
    expect('&lt;img'.allMatches(printer.html!).length, 6);
  });

  testWidgets('no overflow at 320 px, 200% Malayalam', (tester) async {
    await openApp(
      tester,
      location: Routes.doctor,
      data: _nasty(),
      prefs: const Prefs(onboarded: true, checkInAuto: false, lang: Lang.ml),
      size: const Size(320, 640),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('pictures', (tester) async {
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    await tester.runAsync(FullFonts.load);
    for (final (name, lang, theme, width) in [('en', Lang.en, ThemePref.light, 360.0), ('ml', Lang.ml, ThemePref.dark, 360.0)]) {
      await openApp(
        tester,
        location: Routes.doctor,
        data: seed(),
        prefs: Prefs(onboarded: true, checkInAuto: false, lang: lang, theme: theme, activeProfileId: 'seed-p'),
        size: Size(width, 1800),
      );
      await snapshot(tester, '$out/doc-$name.png');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
