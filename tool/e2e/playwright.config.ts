/* The web app's end-to-end tests against the Flutter web build (build/web).
   Run with tool/e2e.sh after tool/build_web.sh. */
import { defineConfig } from '@playwright/test';

const port = Number(process.env.E2E_PORT ?? 4183);

export default defineConfig({
  testDir: 'spec',
  outputDir: '/tmp/lc-e2e/results',
  timeout: 90_000,
  expect: { timeout: 10_000 },
  workers: 1,
  reporter: 'line',
  use: {
    baseURL: `http://127.0.0.1:${port}`,
    viewport: { width: 360, height: 740 },
    timezoneId: 'Asia/Kolkata',
    testIdAttribute: 'flt-semantics-identifier',
    actionTimeout: 15_000,
    channel: 'chrome',
    launchOptions: { args: ['--no-sandbox', '--enable-unsafe-swiftshader'] },
  },
  webServer: { command: `node ../serve.mjs ${port}`, url: `http://127.0.0.1:${port}`, reuseExistingServer: false },
});
