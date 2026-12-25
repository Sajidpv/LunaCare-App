import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/settings/views/pin_settings.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/sample.dart';
import 'support.dart';

Finder button(String text) => find.widgetWithText(LcButton, text);

Future<void> type(Harness h, String key, String digits) async {
  await h.tester.enterText(find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField)), digits);
  await h.settle();
}

void main() {
  test('a PIN needs a secure address in a browser only', () {
    bool at(String address) => cryptoAvailable(web: true, address: Uri.parse(address));
    expect(at('https://example.com/settings'), isTrue);
    expect(at('http://localhost:4180/'), isTrue);
    expect(at('http://127.0.0.1/'), isTrue);
    expect(at('http://192.168.1.4/'), isFalse);
    expect(cryptoAvailable(web: false, address: Uri.parse('http://192.168.1.4/')), isTrue);
  });

  testWidgets('turn on, change and turn off', (tester) async {
    // Tall, so that the message at the bottom covers no button.
    final h = await openView(tester, const PinSettings(), data: sample(), size: const Size(360, 1200));
    expect(find.text('Anyone who can unlock this phone can open LunaCare.'), findsOneWidget);
    await h.tap(button('Turn on a PIN'));
    await h.tap(button('Next'));
    await type(h, 'new-pin', '12');
    await h.tap(button('Next'));
    expect(find.text('Use exactly 6 digits.'), findsOneWidget);
    await type(h, 'new-pin', '123456');
    await type(h, 'repeat-pin', '123457');
    await h.tap(button('Next'));
    expect(find.text('The two PINs are not the same.'), findsOneWidget);
    await type(h, 'repeat-pin', '123456');
    await h.tap(button('Next'));
    expect(h.store.state.pinEnabled, isFalse, reason: 'not on before the code is confirmed');
    final code = tester.widget<SelectableText>(find.byKey(const Key('recovery-code'))).data!.replaceAll(' ', '');
    await tester.enterText(find.byType(TextField), code.substring(code.length - 4));
    await h.settle();
    await h.tap(button('I have written it down'));
    expect(h.store.state.pinEnabled, isTrue);
    expect(find.text('PIN is on.'), findsOneWidget);
    expect(find.text('Anyone with the PIN can see every profile.'), findsOneWidget);

    await h.tap(button('Change PIN'));
    await type(h, 'current-pin', '000000');
    await type(h, 'new-pin', '654321');
    await type(h, 'repeat-pin', '654321');
    await h.tap(button('Save'));
    expect(find.text('That PIN is not right.'), findsOneWidget);
    await type(h, 'current-pin', '123456');
    await h.tap(button('Save'));
    expect(find.text('PIN changed.'), findsOneWidget);
    expect(button('Save'), findsNothing);

    await h.tap(button('Turn off the PIN'));
    await type(h, 'current-pin', '654321');
    await h.tap(button('Save'));
    expect(h.store.state.pinEnabled, isFalse);
    expect(find.text('PIN is off.'), findsOneWidget);
  });

  testWidgets('fits 320 px at 200% in Malayalam', (tester) async {
    final h = await openView(tester, const PinSettings(), data: sample(), prefs: const Prefs(onboarded: true, lang: Lang.ml), size: const Size(320, 640), textScale: 2);
    await h.tap(button(Strings.of(Lang.ml).t('set.pinOn')));
    await h.tap(button(Strings.of(Lang.ml).t('action.next')));
    expect(tester.takeException(), isNull);
  });
}
