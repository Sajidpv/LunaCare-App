import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/dates.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/data/backup.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/settings/views/backup.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/sample.dart';
import 'support.dart';

Finder button(String text) => find.widgetWithText(LcButton, text);

void main() {
  testWidgets('a short passphrase is refused; a good one makes a sealed file', (tester) async {
    final device = useDevice();
    final h = await openView(tester, const MakeBackup(), data: sample());
    expect(find.text('No backup yet.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'short');
    await h.tap(button('Make a backup'));
    expect(find.text('Use at least 10 characters.'), findsOneWidget);
    expect(device.saved, isEmpty);

    await tester.enterText(find.byType(TextField), 'a long passphrase');
    await h.tap(button('Make a backup'));
    expect(find.text('Backup file saved. Check your downloads.'), findsOneWidget);
    final file = device.saved.single;
    expect(file.name, backupFileName(todayLocal()));
    expect(file.type, 'application/json');
    expect(file.text, isNot(contains('secret note')));
    expect((jsonDecode(file.text) as Map)['encrypted'], true);
    expect(h.store.state.prefs.lastBackupAt, matches(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$'));
    expect(find.text('Last backup: ${formatDate(todayLocal(), Lang.en, DateStyle.dayMonthYear)}'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
  });

  testWidgets('without a passphrase she is warned, and more so about private notes', (tester) async {
    final device = useDevice();
    final data = sample().copyWith(logs: [log('2026-09-03').copyWith(ec: () => EcKind.pill)]);
    final h = await openView(tester, const MakeBackup(), data: data);
    await h.tap(find.text('Save without a passphrase'));
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Anyone who gets this file can read everything in it. This includes private notes on sex and contraception.'), findsOneWidget);
    await h.tap(button('Make a backup'));
    expect((jsonDecode(device.saved.single.text) as Map)['encrypted'], false);
  });

  testWidgets('a closed share sheet records no backup', (tester) async {
    useDevice().closes = true;
    final h = await openView(tester, const MakeBackup(), data: sample());
    await h.tap(find.text('Save without a passphrase'));
    await h.tap(button('Make a backup'));
    expect(h.store.state.prefs.lastBackupAt, isNull);
    expect(find.text('No backup yet.'), findsOneWidget);
  });

  Future<String> file(WidgetTester tester, {String? passphrase}) async => (await tester.runAsync(
    () => createBackup(sample(), const Prefs(onboarded: true), passphrase: passphrase, exportedAt: '2026-12-01T00:00:00.000Z', iterations: 10),
  ))!;

  testWidgets('restoring on an empty phone needs the passphrase and no question', (tester) async {
    final device = useDevice();
    final h = await openView(tester, const RestoreBackup(), prefs: const Prefs());
    device.picked = await file(tester, passphrase: 'a long passphrase');
    await h.tap(button('Backup file'));
    await tester.enterText(find.byType(TextField), 'not the right one');
    await h.settle();
    await h.tap(button('Open'));
    expect(find.text('That passphrase is not right, or the file is damaged.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'a long passphrase');
    await h.settle();
    await h.tap(button('Open'));
    expect(find.text('In this file: 1 profiles, 3 periods, 1 daily notes, 1 kit items, 0 list entries.'), findsOneWidget);
    expect(button('Add as new profiles'), findsNothing);
    await h.tap(button('Replace all'));
    expect(find.text('Restored.'), findsOneWidget);
    expect(h.data.periods, hasLength(3));
    expect(h.store.state.prefs.onboarded, isTrue);
    expect(h.store.state.prefs.activeProfileId, 'p1');
  });

  testWidgets('replacing asks first; adding keeps what was there', (tester) async {
    final device = useDevice();
    final h = await openView(tester, const RestoreBackup(), data: sample());
    device.picked = await file(tester);
    await h.tap(button('Backup file'));
    expect(find.textContaining('You may want to make a backup'), findsOneWidget);
    await h.tap(button('Replace all').first);
    expect(find.text('Everything on this phone will be replaced with the file. This cannot be undone.'), findsOneWidget);
    await h.tap(button('Cancel'));
    expect(find.text('Restored.'), findsNothing);
    await h.tap(button('Add as new profiles'));
    expect(h.data.profiles, hasLength(2));
    expect(h.data.periods, hasLength(6));
    expect(find.text('Restored.'), findsOneWidget);
  });

  testWidgets('a file that is not a backup says why; a closed picker changes nothing', (tester) async {
    final device = useDevice();
    final h = await openView(tester, const RestoreBackup(), data: sample());
    device.picked = 'nonsense';
    await h.tap(button('Backup file'));
    expect(find.text('That file is damaged or is not a backup.'), findsOneWidget);
    device.picked = null;
    await h.tap(button('Backup file'));
    expect(find.text('That file is damaged or is not a backup.'), findsOneWidget);
    device.picked = '{"app":"other"}';
    await h.tap(button('Backup file'));
    expect(find.text('That is not a LunaCare backup.'), findsOneWidget);
  });

  testWidgets('fits 320 px at 200% in Malayalam', (tester) async {
    useDevice();
    await openView(
      tester,
      const Column(children: [MakeBackup(), RestoreBackup()]),
      data: sample(),
      prefs: const Prefs(onboarded: true, lang: Lang.ml),
      size: const Size(320, 640),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(find.text(Strings.of(Lang.ml).t('backup.never')), findsOneWidget);
  });
}
