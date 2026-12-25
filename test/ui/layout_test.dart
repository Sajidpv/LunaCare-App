import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:lunacare/ui/layout.dart';
import 'package:lunacare/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/harness.dart';

/// A narrow phone with text at twice its size.
Future<void> show(WidgetTester tester, Widget child) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(320, 800);
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.runAsync(loadFonts);
  await tester.pumpWidget(
    MaterialApp(
      theme: lcTheme(LcColors.light, Lang.ml, fullFonts: true),
      home: Material(child: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  testWidgets('a button beside a long title goes under it', (tester) async {
    await show(tester, Section(title: 'ആരോഗ്യ വിവരങ്ങൾ', trailing: LcButton('മാറ്റങ്ങൾ വരുത്തുക', onTap: () {}), children: const []));
    expect(tester.takeException(), isNull);
    expect(tester.getTopLeft(find.byType(LcButton)).dy, greaterThanOrEqualTo(tester.getBottomLeft(find.byType(Heading)).dy));
  });

  testWidgets('buttons of one row are as tall as each other', (tester) async {
    await show(
      tester,
      ActionRow(
        children: [
          LcButton('ശരി', onTap: () {}),
          LcButton('ഇനി ഒരിക്കലും ചോദിക്കരുത്', onTap: () {}),
        ],
      ),
    );
    final [a, b] = [for (var i = 0; i < 2; i++) tester.getSize(find.byType(LcButton).at(i))];
    expect(a.height, b.height);
  });

  testWidgets('only the summary that the web app marks has a triangle', (tester) async {
    await show(tester, const Column(children: [Details(summary: 'a', children: []), Details(summary: 'b', marker: true, children: [])]));
    expect(find.byType(AnimatedRotation), findsOneWidget);
  });

  testWidgets('the thick edge of an alert stays inside the corner', (tester) async {
    await show(tester, const Panel(alert: true, children: [Text('!')]));
    final panel = find.descendant(of: find.byType(Panel), matching: find.byType(CustomPaint)).first;
    // Nothing is painted at the very corner of the box, outside the rounded card.
    expect(panel, isNot(paints..rect()));
    // The card's own hairline border first, then the edge.
    expect(panel, paints..drrect()..drrect(color: LcColors.light.warnInk));
  });
}
