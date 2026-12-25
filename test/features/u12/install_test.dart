import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/features/settings/views/install_help.dart';
import 'package:lunacare/platform/device.dart';
import 'package:lunacare/ui/controls.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/sample.dart';
import 'support.dart';

void main() {
  testWidgets('installed and in-app browsers are told so, with no steps', (tester) async {
    final device = useDevice()..place = InstallPlace.installed;
    await openView(tester, const InstallHelp(), data: sample());
    expect(find.text('LunaCare is already installed here.'), findsOneWidget);
    expect(find.text('Android (Chrome)'), findsNothing);
    expect(device.prompts, 0);
  });

  testWidgets('in another app', (tester) async {
    useDevice().place = InstallPlace.inApp;
    await openView(tester, const InstallHelp(), data: sample());
    expect(find.textContaining('This browser inside another app cannot install it.'), findsOneWidget);
    expect(find.text('Android (Chrome)'), findsNothing);
  });

  testWidgets('elsewhere: the browser question, Android first, iPhone folded away', (tester) async {
    final device = useDevice()..canPromptInstall = true;
    final h = await openView(tester, const InstallHelp(), data: sample());
    expect(find.text('Android (Chrome)'), findsOneWidget);
    expect(find.text('iPhone and iPad (Safari)'), findsNothing);
    await h.tap(find.text('Using an iPhone?'));
    expect(find.text('iPhone and iPad (Safari)'), findsOneWidget);
    await h.tap(find.widgetWithText(LcButton, 'Install LunaCare'));
    expect(device.prompts, 1);
    expect(find.widgetWithText(LcButton, 'Install LunaCare'), findsNothing);
  });

  testWidgets('on an iPhone only its own steps; fits 320 px at 200% in Malayalam', (tester) async {
    useDevice().place = InstallPlace.ios;
    await openView(tester, const InstallHelp(), data: sample(), prefs: const Prefs(onboarded: true, lang: Lang.ml), size: const Size(320, 640), textScale: 2);
    expect(find.text(Strings.of(Lang.ml).t('install.ios')), findsOneWidget);
    expect(find.text(Strings.of(Lang.ml).t('install.android')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
