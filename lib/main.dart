import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'app/app.dart';
import 'app/routes.dart';
import 'core/fonts.dart';
import 'core/i18n.dart';
import 'data/store.dart';
import 'domain/models.dart';
import 'platform/browser.dart';

/// The splash (web/index.html, or the phone's own) stays until the first real frame, and the
/// first frame is drawn only when her data and words are read: so there is no blank screen
/// and no half-drawn one between the two.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  Browser.instance.usePathAddresses();
  // A page opened over another has an address too, so reload and Back work in a browser.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge).ignore();

  binding.deferFirstFrame();
  final store = LunaStore();
  // A database held up by another tab must not keep the splash for ever: the app then shows
  // its own outline and goes on by itself when the data arrives.
  await store.open().timeout(const Duration(seconds: 6), onTimeout: () {});
  final prefs = store.state.prefs;
  // Settings and the doctor's summary opened directly draw "മലയാളം" in a language choice at once.
  final soon = prefs.lang == Lang.ml || !prefs.onboarded || Uri.base.path.startsWith(Routes.settings) || Uri.base.path.startsWith(Routes.doctor);
  await Future.wait([Strings.load(prefs.lang), if (soon) FullFonts.load()]);

  final refused = switch (Browser.instance.serverStatus) {
    403 => Routes.forbidden,
    _ => null,
  };
  runApp(LunaApp(store: store, initialLocation: refused));
  // In a browser a screen reader user would otherwise first have to find Flutter's hidden
  // "enable accessibility" button.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
  binding.allowFirstFrame();
  await binding.endOfFrame;
  Browser.instance
    ..removeSplash()
    ..startWorker();
  if (!soon) FullFonts.load().ignore();
}
