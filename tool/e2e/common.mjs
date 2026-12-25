/* Shared by the browser checks. Uses the Playwright of the web app's own node_modules. */
import { createRequire } from 'node:module';
import { serve, built } from '../serve.mjs';

export const old = process.env.PERIOD_APP ?? '/home/claude/period-app';
const { chromium } = createRequire(`${old}/package.json`)('@playwright/test');
export const PORT = Number(process.env.PORT ?? 4200 + (process.pid % 700));
export const site = `http://127.0.0.1:${PORT}`;
export const NOW = '2026-12-22T10:40:00+05:30';
export const oldBuild = `${old}/out`;
export { built };

let failed = 0;
export function check(name, ok, more = '') {
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${ok || more === '' ? '' : `: ${typeof more === 'string' ? more : JSON.stringify(more)}`}`);
}

/** Runs `body({browser, use, page})`; `use(dir)` changes which build the address serves. */
export async function run(body) {
  let dir = built;
  const server = await serve(PORT, () => dir);
  const browser = await chromium.launch({ channel: 'chrome', args: ['--no-sandbox', '--enable-unsafe-swiftshader'] });
  const page = async (options = {}) => {
    const context = await browser.newContext({ viewport: { width: 360, height: 740 }, timezoneId: 'Asia/Kolkata', serviceWorkers: 'block', ...options });
    const p = await context.newPage();
    p.problems = [];
    p.on('pageerror', (e) => p.problems.push(e.message));
    p.on('console', (m) => m.type() === 'error' && !/status of 40[34]/.test(m.text()) && p.problems.push(m.text()));
    p.on('request', (r) => {
      const u = new URL(r.url());
      if (u.protocol.startsWith('http') && u.host !== `127.0.0.1:${PORT}`) p.problems.push(`external ${u.host}`);
    });
    return p;
  };
  try {
    await body({ browser, page, use: (d) => (dir = d) });
  } catch (e) {
    check('no exception', false, String(e.stack ?? e));
  } finally {
    await browser.close();
    server.close();
  }
  console.log(failed ? `${failed} failed` : 'all passed');
  process.exitCode = failed ? 1 : 0;
}

/** Flutter is up: the splash of index.html is gone. */
export const up = (page) => page.waitForFunction(() => !document.getElementById('splash') && document.querySelector('flt-semantics'), null, { timeout: 60_000 });

/** Every row of the database as stored. */
export const dump = (page) => page.evaluate(async () => {
  const db = await new Promise((ok, no) => {
    const r = indexedDB.open('thinkal');
    r.onsuccess = () => ok(r.result);
    r.onerror = () => no(r.error);
  });
  const out = {};
  for (const store of ['meta', 'records']) {
    out[store] = await new Promise((ok) => {
      const r = db.transaction(store).objectStore(store).getAll();
      r.onsuccess = () => ok(r.result);
    });
  }
  db.close();
  return out;
});
