#!/bin/sh
# Release archive for the App Store (on a Mac): Dart names obfuscated. Keep symbols/ for each release.
set -e
cd "$(dirname "$0")/.."
# The Flutter version of .fvmrc, when FVM has linked it here.
[ -d .fvm/flutter_sdk/bin ] && PATH="$PWD/.fvm/flutter_sdk/bin:$PATH"
version=$(sed -n 's/^version: *//p' pubspec.yaml)
flutter build ipa --release --obfuscate --split-debug-info="symbols/ios-$version"
