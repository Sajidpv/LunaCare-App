#!/bin/sh
# Release bundle for Google Play: Dart names obfuscated, R8 on. Keep symbols/ for each release.
# Usage: tool/build_android.sh [appbundle|apk]
set -e
cd "$(dirname "$0")/.."
# The Flutter version of .fvmrc, when FVM has linked it here.
[ -d .fvm/flutter_sdk/bin ] && PATH="$PWD/.fvm/flutter_sdk/bin:$PATH"
[ -f android/key.properties ] || { echo "android/key.properties is missing: a release must not be signed with the debug key." >&2; exit 1; }
version=$(sed -n 's/^version: *//p' pubspec.yaml)
flutter build "${1:-appbundle}" --release --obfuscate --split-debug-info="symbols/android-$version"
