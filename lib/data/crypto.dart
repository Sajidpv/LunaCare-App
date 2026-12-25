/// AES-GCM and PBKDF2, the same bytes as the web app's src/lib/crypto.ts.
///
/// `package:webcrypto` calls the browser's own WebCrypto on the web and BoringSSL on
/// Android and iOS, so one implementation reads data and backups made by either.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:webcrypto/webcrypto.dart';

/// Never lower: it is also stored beside each wrapped key, so old values still open.
const pbkdf2Iterations = 600000;

class Wrap {
  const Wrap({required this.salt, required this.iv, required this.wrapped});
  factory Wrap.fromJson(Map<Object?, Object?> j) => Wrap(salt: j['salt']! as String, iv: j['iv']! as String, wrapped: j['wrapped']! as String);
  final String salt;
  final String iv;
  final String wrapped;
  Map<String, Object?> toJson() => {'salt': salt, 'iv': iv, 'wrapped': wrapped};
}

class Sealed {
  const Sealed({required this.iv, required this.ct});
  final String iv;
  final String ct;
  Map<String, Object?> toJson() => {'iv': iv, 'ct': ct};
}

Uint8List randomBytes(int n) {
  final bytes = Uint8List(n);
  fillRandomBytes(bytes);
  return bytes;
}

Uint8List _utf8(String s) => utf8.encode(s);

Future<AesGcmSecretKey> deriveKey(String secret, Uint8List salt, int iterations) async {
  final base = await Pbkdf2SecretKey.importRawKey(_utf8(secret));
  final bits = await base.deriveBits(256, Hash.sha256, salt, iterations);
  return AesGcmSecretKey.importRawKey(bits);
}

Uint8List generateDek() => randomBytes(32);

Future<AesGcmSecretKey> importDek(Uint8List raw) => AesGcmSecretKey.importRawKey(raw);

/// [aad] ties the text to the record or file it belongs to.
Future<Sealed> encryptText(AesGcmSecretKey key, String plain, String aad) async {
  final iv = randomBytes(12);
  final ct = await key.encryptBytes(_utf8(plain), iv, additionalData: _utf8(aad));
  return Sealed(iv: base64.encode(iv), ct: base64.encode(ct));
}

/// Throws if the key, data or additional data do not match.
Future<String> decryptText(AesGcmSecretKey key, Sealed sealed, String aad) async =>
    utf8.decode(await key.decryptBytes(base64.decode(sealed.ct), base64.decode(sealed.iv), additionalData: _utf8(aad)));

Future<Wrap> wrapDek(Uint8List dek, String secret, int iterations) async {
  final salt = randomBytes(16);
  final iv = randomBytes(12);
  final kek = await deriveKey(secret, salt, iterations);
  return Wrap(salt: base64.encode(salt), iv: base64.encode(iv), wrapped: base64.encode(await kek.encryptBytes(dek, iv)));
}

/// Returns null for a wrong secret: a successful unwrap is the PIN check.
Future<Uint8List?> unwrapDek(Wrap wrap, String secret, int iterations) async {
  final kek = await deriveKey(secret, base64.decode(wrap.salt), iterations);
  try {
    return await kek.decryptBytes(base64.decode(wrap.wrapped), base64.decode(wrap.iv));
  } on Object {
    return null;
  }
}

final _pin = RegExp(r'^\d{6}$');
bool isValidPin(String pin) => _pin.hasMatch(pin);

const _crockford = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/// 20 Crockford base32 characters (100 bits). 256 is a multiple of 32, so unbiased.
String generateRecoveryCode() => randomBytes(20).map((b) => _crockford[b % 32]).join();

String formatRecoveryCode(String code) => RegExp('.{1,4}').allMatches(code).map((m) => m[0]).join(' ');

String normalizeRecoveryCode(String input) => input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '').replaceAll('O', '0').replaceAll(RegExp('[IL]'), '1');

/// UI deterrent, in ms: after 5 failures wait 30 s, doubling to 15 minutes.
int retryDelayMs(int fails) {
  if (fails < 5) return 0;
  const most = 15 * 60000;
  return fails > 10 ? most : (30000 * (1 << (fails - 5))).clamp(0, most);
}
