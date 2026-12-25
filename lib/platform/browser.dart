/// The few things only a browser has. On Android and iOS every one does nothing.
library;

import 'package:flutter/foundation.dart';

import 'browser_stub.dart' if (dart.library.js_interop) 'browser_web.dart' as platform;

abstract interface class Browser {
  static final Browser instance = platform.createBrowser();

  /// Addresses without `#/`, and with the part after # kept (Settings has one for each view).
  void usePathAddresses();

  /// True when the page behind this one in the browser's history is ours, after a reload too.
  bool get canGoBack;
  void back();

  /// Fades out and removes the splash drawn by web/index.html.
  void removeSplash();

  /// `theme-color`, and the page colour behind Flutter (seen when the window is resized).
  void setGround({required int color, required bool dark, required String lang});
  set title(String value);

  /// The 404 or 403 that the server sent this page with; see tool/postbuild.dart.
  int? get serverStatus;

  /// Registers /sw.js. A new version waits until [applyUpdate].
  void startWorker();
  ValueListenable<bool> get updateReady;
  void applyUpdate();

  /// Asks "leave this page?" while an edit is not saved.
  set unsaved(bool value);
}
