import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:web/web.dart' as web;

import 'browser.dart';

Browser createBrowser() => _WebBrowser();

@JS('lunaSplashDone')
external void _splashDone();

class _WebBrowser implements Browser {
  final ValueNotifier<bool> _ready = ValueNotifier(false);
  web.ServiceWorker? _waiting;
  web.EventListener? _warn;

  @override
  void usePathAddresses() => setUrlStrategy(PathUrlStrategy(BrowserPlatformLocation(), true));

  // Flutter numbers its history entries from 0.
  @override
  bool get canGoBack {
    final state = web.window.history.state.dartify();
    return state is Map && ((state['serialCount'] as num?) ?? 0) > 0;
  }

  @override
  void back() => web.window.history.back();

  @override
  void removeSplash() => _splashDone();

  @override
  void setGround({required int color, required bool dark, required String lang}) {
    final css = '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final root = web.document.documentElement! as web.HTMLElement;
    root.lang = lang;
    root.style.colorScheme = dark ? 'dark' : 'light';
    web.document.body?.style.background = css;
    final metas = web.document.querySelectorAll('meta[name=theme-color]');
    for (var i = 0; i < metas.length; i++) {
      (metas.item(i)! as web.HTMLMetaElement)
        ..removeAttribute('media')
        ..content = css;
    }
  }

  @override
  set title(String value) => web.document.title = value;

  @override
  int? get serverStatus {
    final meta = web.document.querySelector('meta[name=lunacare-status]') as web.HTMLMetaElement?;
    return meta == null ? null : int.tryParse(meta.content);
  }

  @override
  void startWorker() {
    if (!kReleaseMode) return;
    final web.ServiceWorkerContainer workers;
    try {
      workers = web.window.navigator.serviceWorker;
    } on Object {
      return;
    }
    Future<void> register() async {
      try {
        final registration = await workers.register('/sw.js'.toJS).toDart;
        void check() {
          // An installed worker is an update only if one is already in charge of this page.
          if (registration.waiting case final waiting? when workers.controller != null) {
            _waiting = waiting;
            _ready.value = true;
          }
        }

        check();
        unawaited(_keepEngine(workers));
        registration.addEventListener(
          'updatefound',
          ((web.Event _) => registration.installing?.addEventListener('statechange', ((web.Event _) => check()).toJS)).toJS,
        );
      } on Object {
        // Offline use is then not available; everything else is.
        return;
      }
    }

    // The first install downloads every file, so it waits until the page is up and quiet.
    workers.controller != null ? unawaited(register()) : Timer(const Duration(seconds: 3), register);
  }

  /// So that the app opens offline after a first visit too (see web/sw.js).
  Future<void> _keepEngine(web.ServiceWorkerContainer workers) async {
    try {
      final registration = await workers.ready.toDart;
      final loaded = web.window.performance.getEntriesByType('resource').toDart;
      registration.active?.postMessage({
        'keep': [for (final entry in loaded) Uri.parse(entry.name).path],
      }.jsify());
    } on Object {
      // The files are kept when they are next asked for.
    }
  }

  @override
  ValueListenable<bool> get updateReady => _ready;

  @override
  void applyUpdate() {
    web.window.navigator.serviceWorker.addEventListener(
      'controllerchange',
      ((web.Event _) => web.window.location.reload()).toJS,
      web.AddEventListenerOptions(once: true),
    );
    _waiting?.postMessage('skipWaiting'.toJS);
  }

  @override
  set unsaved(bool value) {
    if (_warn case final old?) web.window.removeEventListener('beforeunload', old);
    _warn = value ? ((web.Event e) => e.preventDefault()).toJS : null;
    if (_warn case final next?) web.window.addEventListener('beforeunload', next);
  }
}
