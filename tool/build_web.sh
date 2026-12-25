#!/bin/sh
# The web build for hosting: build/web. WebAssembly, with JavaScript for older browsers.
# One at a time (the machine has 7 GB).
set -e
cd "$(dirname "$0")/.."
# The Flutter version of .fvmrc, when FVM has linked it here.
[ -d .fvm/flutter_sdk/bin ] && PATH="$PWD/.fvm/flutter_sdk/bin:$PATH"
exec 9>/tmp/lunacare-build.lock
flock 9 2>/dev/null || true
flutter build web --release --wasm --no-web-resources-cdn --no-source-maps --pwa-strategy=none "$@"
dart run tool/postbuild.dart
