import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    keepDataOnThisPhone()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Printing for lib/platform/device_native.dart.
    let channel = FlutterMethodChannel(
      name: "com.lunacare/print", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "print", let arguments = call.arguments as? [String: Any],
        let html = arguments["html"] as? String
      else { return result(FlutterMethodNotImplemented) }
      self?.printHtml(html)
      result(nil)
    }
  }

  /// The folder of the database (lib/data/db/native_db.dart): never in an iCloud or computer
  /// backup, and unreadable while the phone is locked. New files in it are protected the same way.
  private func keepDataOnThisPhone() {
    let files = FileManager.default
    guard let documents = files.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
    var folder = documents.appendingPathComponent("store", isDirectory: true)
    let protection: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.complete]
    try? files.createDirectory(at: folder, withIntermediateDirectories: true, attributes: protection)
    try? files.setAttributes(protection, ofItemAtPath: folder.path)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? folder.setResourceValues(values)
  }

  private func printHtml(_ html: String) {
    let info = UIPrintInfo(dictionary: nil)
    info.outputType = .general
    let title = html.range(of: "(?<=<title>)[^<]+", options: .regularExpression)
    info.jobName = title.map { String(html[$0]) } ?? "document"
    let formatter = UIMarkupTextPrintFormatter(markupText: html)
    formatter.perPageContentInsets = UIEdgeInsets(top: 36, left: 36, bottom: 36, right: 36)
    let controller = UIPrintInteractionController.shared
    controller.printInfo = info
    controller.printFormatter = formatter
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }.first { $0.isKeyWindow }
    // An iPad shows the dialog from a place on the screen.
    if UIDevice.current.userInterfaceIdiom == .pad, let view = window?.rootViewController?.view {
      let middle = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
      controller.present(from: middle, in: view, animated: true, completionHandler: nil)
    } else {
      controller.present(animated: true, completionHandler: nil)
    }
  }
}
