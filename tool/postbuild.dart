/// Finishes build/web after `flutter build web` (tool/build_web.sh runs both):
/// the policy in every page and header file, 404.html and 403.html, and the offline list.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

void main() {
  final out = Directory.fromUri(Platform.script.resolve('../build/web/'));
  File at(String path) => File('${out.path}$path');

  // Never served, or not used by this app.
  for (final f in out.listSync(recursive: true).whereType<File>()) {
    if (f.path.endsWith('.symbols') || f.path.endsWith('.map') || f.path.endsWith('.last_build_id') || f.path.endsWith('NOTICES.Z')) f.deleteSync();
  }
  for (final name in [
    'canvaskit/webparagraph',
    'canvaskit/wimp.js',
    'canvaskit/wimp.wasm',
    'canvaskit/skwasm_heavy.js',
    'canvaskit/skwasm_heavy.wasm',
    'flutter_service_worker.js',
  ]) {
    final path = '${out.path}$name';
    if (FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound) File(path).deleteSync(recursive: true);
  }

  final page = at('index.html').readAsStringSync();
  final hashes = [
    for (final m in RegExp(r'<script>([\s\S]*?)</script>').allMatches(page)) "'sha256-${base64.encode(sha256.convert(utf8.encode(m[1]!)).bytes)}'",
  ];
  if (hashes.length != 1) throw StateError('index.html should have one inline script');
  final policy = [
    "default-src 'self'",
    "script-src 'self' 'wasm-unsafe-eval' ${hashes.join(' ')}",
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' data: blob:",
    "font-src 'self'",
    "connect-src 'self'",
    "worker-src 'self'",
    "manifest-src 'self'",
    "frame-src 'self'",
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'none'",
  ].join('; ');
  const charset = '<meta charset="UTF-8">';
  if (!page.contains(charset)) throw StateError('No charset tag');
  String withHead(String more) => page.replaceFirst(charset, '$charset\n  <meta http-equiv="Content-Security-Policy" content="$policy">$more');
  at('index.html').writeAsStringSync(withHead(''));
  for (final code in [404, 403]) {
    at('$code.html').writeAsStringSync(withHead('\n  <meta name="lunacare-status" content="$code">'));
  }
  for (final name in ['.htaccess', '_headers']) {
    final file = at(name);
    // Older flutter tools leave dot files behind.
    final text = file.existsSync() ? file.readAsStringSync() : File.fromUri(Platform.script.resolve('../web/$name')).readAsStringSync();
    file.writeAsStringSync(text.replaceAll('{{CSP}}', policy));
  }

  final files = [for (final f in out.listSync(recursive: true).whereType<File>()) f.path.substring(out.path.length).replaceAll(r'\', '/')]..sort();
  final served = files.where((f) => !const ['.htaccess', '_headers', '_redirects', 'sw.js', '404.html', '403.html'].contains(f)).toList();
  // The engine comes in versions for different browsers: each saves only the one it uses.
  bool rest(String f) => f.startsWith('canvaskit/') || f.startsWith('main.dart.') && !_onlyJs(served);
  final version = sha256.convert([
    for (final f in [...served, 'sw.js']) ...[...utf8.encode(f), ...sha256.convert(at(f).readAsBytesSync()).bytes],
  ]);
  String list(Iterable<String> all) => jsonEncode([for (final f in all) '/$f']);
  final worker = at('sw.js');
  worker.writeAsStringSync(
    worker
        .readAsStringSync()
        .replaceFirst('__VERSION__', version.toString().substring(0, 16))
        .replaceFirst('__CORE__;', '${list(served.where((f) => !rest(f)))};')
        .replaceFirst('__REST__;', '${list(served.where(rest))};'),
  );

  stdout.writeln('postbuild: ${served.length} files. First load, compressed:');
  for (final f in served.where((f) => RegExp(r'\.(js|mjs|wasm|ttf|json|html)$').hasMatch(f))) {
    final bytes = at(f).readAsBytesSync();
    final size = gzip.encode(bytes).length;
    if (size > 5000) stdout.writeln('  ${(size / 1024).round().toString().padLeft(5)} kB  $f');
  }
}

bool _onlyJs(List<String> files) => !files.contains('main.dart.wasm');
