import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunacare/data/db/native_db.dart';
import 'package:lunacare/platform/device.dart';
import 'package:lunacare/platform/device_native.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('printing hands the document to the phone, and holds the lock meanwhile', () async {
    const channel = MethodChannel('com.lunacare/print');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      LockHold.release();
    });
    const html = '<!doctype html><html lang="ml"><title>Summary</title><p>അഞ്ജു</p></html>';
    await NativeDevice().printHtml(html);
    expect(calls.single.method, 'print');
    expect(calls.single.arguments, {'html': html});
    expect(LockHold.held, isTrue);
  });

  test('on iOS the database is in the folder kept out of backups', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(NativeDb.pathFor('thinkal'), 'store/thinkal.db');
    expect(NativeDb.pathFor('/tmp/x.db'), '/tmp/x.db');
    expect(NativeDb.pathFor(':memory:'), ':memory:');
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(NativeDb.pathFor('thinkal'), 'thinkal.db');
  });
}
