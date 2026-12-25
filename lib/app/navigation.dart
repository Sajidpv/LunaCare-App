/// Moving between pages. Use these, not go/push/pop, so that Back does the same everywhere.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../platform/browser.dart';
import 'routes.dart';

extension AppNavigation on BuildContext {
  /// Opens a page over this one. A tab replaces what is open instead.
  void open(String location) {
    if (Routes.tabs.contains(location)) {
      go(location);
    } else {
      push(location);
    }
  }

  /// To the page before this one, or to [parent] when this one was opened directly.
  void back([String parent = Routes.today]) {
    // In a browser its own history is used, so that its Forward button works too.
    if (kIsWeb) return Browser.instance.canGoBack ? Browser.instance.back() : go(parent);
    canPop() ? pop() : go(parent);
  }
}
