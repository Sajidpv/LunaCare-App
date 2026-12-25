/// Android and iOS. Printing is work package P (PORT_PLAN.md).
library;

import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'device.dart';

Device createDevice() => NativeDevice();

class NativeDevice implements Device {
  static const _channel = MethodChannel('com.lunacare/print');

  @override
  InstallPlace get place => InstallPlace.installed;
  @override
  bool get canPromptInstall => false;
  @override
  Future<void> promptInstall() async {}

  @override
  Future<bool> saveFile(String name, String text, String mimeType) async {
    LockHold.hold();
    final file = XFile.fromData(utf8.encode(text), mimeType: mimeType, name: name);
    final result = await SharePlus.instance.share(ShareParams(files: [file], fileNameOverrides: [name]));
    return result.status != ShareResultStatus.dismissed;
  }

  @override
  Future<String?> pickTextFile({required int maxBytes}) async {
    LockHold.hold();
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'JSON',
          extensions: ['json'],
          mimeTypes: ['application/json', 'application/octet-stream', 'text/plain'],
          uniformTypeIdentifiers: ['public.json', 'public.text', 'public.data'],
        ),
      ],
    );
    if (file == null) return null;
    if (await file.length() > maxBytes) return ' ' * (maxBytes + 1);
    return utf8.decode(await file.readAsBytes(), allowMalformed: true);
  }

  @override
  Future<bool> shareText(String text) async {
    LockHold.hold();
    return (await SharePlus.instance.share(ShareParams(text: text))).status != ShareResultStatus.unavailable;
  }

  @override
  Future<void> copy(String text) => Clipboard.setData(ClipboardData(text: text));

  @override
  Future<bool> openLink(Uri link) async {
    if (!allowedSchemes.contains(link.scheme)) return false;
    LockHold.hold();
    try {
      return await launchUrl(link, mode: LaunchMode.externalApplication);
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> printHtml(String html) async {
    LockHold.hold();
    await _channel.invokeMethod<void>('print', {'html': html});
  }
}
