import 'package:flutter/foundation.dart';

import 'browser.dart';

Browser createBrowser() => _NoBrowser();

class _NoBrowser implements Browser {
  @override
  void usePathAddresses() {}
  @override
  bool get canGoBack => false;
  @override
  void back() {}
  @override
  void removeSplash() {}
  @override
  void setGround({required int color, required bool dark, required String lang}) {}
  @override
  set title(String value) {}
  @override
  int? get serverStatus => null;
  @override
  void startWorker() {}
  @override
  final ValueListenable<bool> updateReady = ValueNotifier(false);
  @override
  void applyUpdate() {}
  @override
  set unsaved(bool value) {}
}
