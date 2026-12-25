library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'device.dart';

Device createDevice() => WebDevice();

class WebDevice implements Device {
  WebDevice() {
    // web/index.html keeps the browser's question, which comes before Flutter is up.
    web.window.addEventListener('appinstalled', ((web.Event _) => _forget()).toJS);
  }

  static final _phone = RegExp('iPad|iPhone|iPod');
  static final _inApp = RegExp(r'FBAN|FBAV|Instagram|WhatsApp|Line/|; wv\)');

  void _forget() => globalContext['lunaInstall'] = null;

  @override
  InstallPlace get place {
    final nav = web.window.navigator;
    final standalone = (nav as JSObject)['standalone'];
    if (web.window.matchMedia('(display-mode: standalone)').matches || standalone.dartify() == true) return InstallPlace.installed;
    if (_inApp.hasMatch(nav.userAgent)) return InstallPlace.inApp;
    if (_phone.hasMatch(nav.userAgent) || (nav.platform == 'MacIntel' && nav.maxTouchPoints > 1)) return InstallPlace.ios;
    return InstallPlace.other;
  }

  @override
  bool get canPromptInstall => globalContext['lunaInstall'].isDefinedAndNotNull;

  @override
  Future<void> promptInstall() async {
    final event = globalContext['lunaInstall'] as JSObject?;
    _forget();
    if (event != null) await event.callMethod<JSPromise<JSAny?>>('prompt'.toJS).toDart;
  }

  @override
  Future<bool> saveFile(String name, String text, String mimeType) async {
    final url = web.URL.createObjectURL(web.Blob([text.toJS].toJS, web.BlobPropertyBag(type: mimeType)));
    (web.document.createElement('a') as web.HTMLAnchorElement)
      ..href = url
      ..download = name
      ..click();
    Timer(const Duration(seconds: 10), () => web.URL.revokeObjectURL(url));
    return true;
  }

  @override
  Future<String?> pickTextFile({required int maxBytes}) {
    LockHold.hold();
    final done = Completer<String?>();
    final input = web.document.createElement('input') as web.HTMLInputElement
      ..type = 'file'
      ..accept = '.json,application/json'
      ..style.display = 'none';
    // In the page, so that every browser reports the choice.
    web.document.body!.append(input);
    void finish(String? text) {
      input.remove();
      if (!done.isCompleted) done.complete(text);
    }

    input.addEventListener('cancel', ((web.Event _) => finish(null)).toJS);
    input.addEventListener(
      'change',
      ((web.Event _) {
        final file = input.files?.item(0);
        if (file == null) return finish(null);
        if (file.size > maxBytes) return finish(' ' * (maxBytes + 1));
        file.text().toDart.then((t) => finish(t.toDart), onError: (Object _) => finish(null));
      }).toJS,
    );
    input.click();
    return done.future;
  }

  @override
  Future<bool> shareText(String text) async {
    if (!(web.window.navigator as JSObject).has('share')) return false;
    LockHold.hold();
    try {
      await web.window.navigator.share(web.ShareData(text: text)).toDart;
    } on Object {
      // She closed it.
    }
    return true;
  }

  @override
  Future<void> copy(String text) async {
    await web.window.navigator.clipboard.writeText(text).toDart;
  }

  @override
  Future<bool> openLink(Uri link) async {
    if (!allowedSchemes.contains(link.scheme)) return false;
    if (link.scheme == 'https') {
      web.window.open('$link', '_blank', 'noopener,noreferrer');
    } else {
      LockHold.hold();
      web.window.location.href = '$link';
    }
    return true;
  }

  /// In a frame of its own: a Flutter page is one picture and cannot be printed as text.
  @override
  Future<void> printHtml(String html) async {
    LockHold.hold();
    web.document.getElementById('luna-print')?.remove();
    final frame = web.document.createElement('iframe') as web.HTMLIFrameElement
      ..id = 'luna-print'
      ..title = 'print'
      ..style.cssText = 'position:fixed;right:0;bottom:0;width:0;height:0;border:0;visibility:hidden';
    final loaded = Completer<void>();
    frame.addEventListener('load', ((web.Event _) => loaded.isCompleted ? null : loaded.complete()).toJS);
    frame.srcdoc = html.toJS;
    web.document.body!.append(frame);
    await loaded.future;
    await frame.contentWindow!.document.fonts.ready.toDart;
    frame.contentWindow!
      ..focus()
      ..print();
  }
}
