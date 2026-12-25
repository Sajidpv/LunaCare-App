/// Shows one view of Settings by itself, with what app.dart puts around a page. (The Settings
/// page that holds them is package U14.)
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/app/actions.dart';
import 'package:lunacare/app/page.dart';
import 'package:lunacare/app/session.dart';
import 'package:lunacare/core/i18n.dart';
import 'package:lunacare/data/store.dart';
import 'package:lunacare/domain/models.dart';
import 'package:lunacare/platform/device.dart';
import 'package:lunacare/ui/sheet.dart';
import 'package:lunacare/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/harness.dart';
import '../../helpers/memory_db.dart';

class FakeDevice implements Device {
  @override
  InstallPlace place = InstallPlace.other;
  @override
  bool canPromptInstall = false;
  int prompts = 0;
  bool closes = false;
  String? picked;
  final saved = <({String name, String text, String type})>[];

  @override
  Future<void> promptInstall() async {
    prompts++;
    canPromptInstall = false;
  }

  @override
  Future<bool> saveFile(String name, String text, String mimeType) async {
    if (closes) return false;
    saved.add((name: name, text: text, type: mimeType));
    return true;
  }

  @override
  Future<String?> pickTextFile({required int maxBytes}) async => picked;
  @override
  Future<bool> shareText(String text) async => true;
  @override
  Future<void> copy(String text) async {}
  @override
  Future<bool> openLink(Uri link) async => true;
  @override
  Future<void> printHtml(String html) async {}
}

Future<Harness> openView(
  WidgetTester tester,
  Widget view, {
  AppData? data,
  Prefs prefs = const Prefs(onboarded: true, checkInAuto: false),
  Size size = const Size(360, 740),
  double textScale = 1,
  bool dark = false,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  late LunaStore store;
  await tester.runAsync(() async {
    await loadFonts();
    await Strings.load(Lang.en);
    await Strings.load(Lang.ml);
    store = LunaStore(db: fileDb(tempDbPath()), iterations: 10, now: () => testNow.millisecondsSinceEpoch);
    await store.open();
    if (data != null) {
      await store.commit(putAll(data));
      await store.setPrefs((_) => prefs);
    } else {
      await store.setPrefs((_) => prefs);
    }
  });
  final session = SessionCubit(store, now: () => testNow);
  final toasts = ToastCubit();
  await tester.pumpWidget(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: store),
        RepositoryProvider.value(value: AppActions(store, toasts)),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: session),
          BlocProvider.value(value: toasts),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: lcTheme(LcColors.resolve(dark: dark), prefs.lang, fullFonts: true),
          builder: (context, child) => StringsScope(
            strings: Strings.of(prefs.lang, discreet: prefs.discreet),
            child: DefaultTextStyle(
              style: context.type.body.copyWith(color: context.colors.ink),
              child: child!,
            ),
          ),
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(Space.gutter),
                  child: FormColumn(children: [view]),
                ),
                const Positioned(left: 12, right: 12, bottom: 12, child: ToastView()),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  final h = Harness(tester, store);
  await h.settle();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      toasts.hide();
      await session.close();
      await toasts.close();
      store.close();
    });
  });
  return h;
}

/// Puts [device] in place of the phone for one test.
FakeDevice useDevice() {
  final real = Device.instance;
  final device = FakeDevice();
  Device.instance = device;
  addTearDown(() => Device.instance = real);
  return device;
}
