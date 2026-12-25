/// Files, sharing, calls and printing: src/lib/device.ts. Nothing here sends data by itself;
/// each is started by her tap.
library;

import 'device_native.dart' if (dart.library.js_interop) 'device_web.dart' as platform;

/// How LunaCare is running, for the "Install" page.
enum InstallPlace { installed, inApp, ios, other }

abstract interface class Device {
  static Device instance = platform.createDevice();

  InstallPlace get place;

  /// True when the browser offers its own install question.
  bool get canPromptInstall;
  Future<void> promptInstall();

  /// Web: downloads the file. Android and iOS: the share sheet, from which she can save it or
  /// open it in the calendar app. False if she closed it.
  Future<bool> saveFile(String name, String text, String mimeType);

  /// The text of a file she picks, or null. A file above [maxBytes] gives a longer text than
  /// allowed rather than being read whole.
  Future<String?> pickTextFile({required int maxBytes});

  /// The system's share sheet. False when there is none.
  Future<bool> shareText(String text);
  Future<void> copy(String text);

  /// Only tel:, whatsapp: and https: are opened.
  Future<bool> openLink(Uri link);

  /// Prints an HTML document (the doctor summary) through the system's print dialog, where it
  /// can also be saved as PDF.
  Future<void> printHtml(String html);
}

/// A file picker or share sheet she opened hides the app. Without this, "lock at once" would
/// lock it before the chosen file arrives.
abstract final class LockHold {
  static DateTime _until = DateTime(0);
  static void hold() => _until = DateTime.now().add(const Duration(minutes: 5));
  static bool get held => DateTime.now().isBefore(_until);
  static void release() => _until = DateTime(0);
}

const allowedSchemes = {'tel', 'whatsapp', 'https'};
