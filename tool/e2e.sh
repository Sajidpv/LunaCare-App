#!/bin/sh
# The end-to-end tests, with the Playwright of the web app's node_modules.
# Usage: tool/e2e.sh [spec names or playwright options...]   (after tool/build_web.sh)
here="$(cd "$(dirname "$0")" && pwd)"
app="${PERIOD_APP:-/home/claude/period-app}"
NODE_PATH="$app/node_modules" exec "$app/node_modules/.bin/playwright" test -c "$here/e2e/playwright.config.ts" "$@"
