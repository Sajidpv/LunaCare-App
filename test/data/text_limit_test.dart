/// Fields are limited as lib/data/validate.dart reads them, so what can be typed and saved can
/// also be restored from a backup.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/data/backup.dart';
import 'package:lunacare/domain/limits.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/harness.dart';
import '../helpers/sample.dart';

/// Five UTF-16 units, seen as one or two letters.
const word = 'സ്ത്രീ';

TextEditingValue typed(String text) => TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));

void main() {
  test('the limit counts UTF-16 units and never splits a letter', () {
    const limit = Utf16LengthLimit(Limits.name);
    final long = word * 20;
    final cut = limit.formatEditUpdate(TextEditingValue.empty, typed(long)).text;
    expect(cut.length, lessThanOrEqualTo(Limits.name));
    expect(long.characters.take(cut.characters.length).toString(), cut, reason: 'whole letters only');
    // A sign typed after the last letter leaves that letter.
    final almost = 'a' * (Limits.name - 1);
    final full = '$almostക';
    expect(limit.formatEditUpdate(typed(almost), typed(full)).text, full);
    expect(limit.formatEditUpdate(typed(full), typed('$fullി')).text, full);
    // Emoji are two units each.
    expect(limit.formatEditUpdate(TextEditingValue.empty, typed('🌸' * 30)).text, '🌸' * 20);
  });

  testWidgets('a long Malayalam name is saved and restored from the backup', (tester) async {
    final h = await openApp(tester, location: '/settings#profile', data: sample());
    final t = Strings.of(Lang.en);
    await h.tap(find.text(t.t('action.edit')).first);
    await tester.enterText(find.byKey(const Key('profile-name')), word * 20);
    await h.settle();
    await h.tap(find.text(t.t('action.save')).last);
    final name = h.data.profiles.single.name;
    expect(name, startsWith(word));
    expect(name.length, lessThanOrEqualTo(Limits.name));
    // Saved.
    await tester.pump(const Duration(seconds: 9));

    final read = await tester.runAsync(() async {
      final file = await createBackup(h.data, h.store.state.prefs, exportedAt: '2026-12-22T05:10:00.000Z');
      return parseBackup(file, today: '2026-12-22');
    });
    expect(read, isA<BackupRead>());
    expect((read! as BackupRead).data.profiles.single.name, name);
  });
}
