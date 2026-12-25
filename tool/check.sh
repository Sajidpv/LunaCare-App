#!/bin/sh
# Analysis and tests, one run at a time on this machine. Usage: tool/check.sh [test paths...]
set -e
cd "$(dirname "$0")/.."
# The Flutter version of .fvmrc, when FVM has linked it here.
[ -d .fvm/flutter_sdk/bin ] && PATH="$PWD/.fvm/flutter_sdk/bin:$PATH"
exec 9>/tmp/lunacare-build.lock
flock 9 2>/dev/null || true # macOS has no flock
flutter analyze
flutter test "$@"
