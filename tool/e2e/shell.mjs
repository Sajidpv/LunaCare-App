/* Addresses, guards, history, the splash and offline use, on the finished web build. */
import { check, dump, NOW, oldBuild, built, run, site, up } from './common.mjs';
import { loadSeed } from './load_seed.mjs';

const path = (page) => page.evaluate(() => location.pathname + location.search + location.hash);
const button = (page, name) => page.getByRole('button', { name, exact: typeof name === 'string' });

await run(async ({ page: open, use }) => {
  // First visit.
  let page = await open();
  for (const from of ['/', '/calendar', '/settings/#privacy']) {
    await page.goto(site + from);
    await up(page);
    check(`before the welcome steps ${from} leads to them`, (await path(page)) === '/welcome', await path(page));
  }
  const gone = await page.goto(`${site}/no/such/page`);
  await up(page);
  check('unknown address: 404 answer and page', gone.status() === 404 && await page.getByText('Page not found').count() > 0);
  const no = await page.goto(`${site}/.git/config`);
  await up(page);
  check('refused address: 403 answer and page', no.status() === 403 && await page.getByText("You can't open this page").count() > 0);
  for (const bad of ['//evil.example', '/%2F%2Fevil.example', '/\\evil.example', '/calendar/..%2F..%2Fx', '/weeks%00']) {
    await page.goto(site + bad).catch(() => undefined);
    await page.waitForTimeout(1200);
    check(`${bad} stays here`, new URL(page.url()).origin === site, page.url());
  }

  // With data.
  page = await open();
  await page.clock.setFixedTime(new Date(NOW));
  await loadSeed(page);
  await page.goto(`${site}/welcome`);
  await up(page);
  check('after the welcome steps /welcome leads to Today', (await path(page)) === '/', await path(page));
  await page.goto(`${site}/weeks/timer`);
  await up(page);
  check('a pregnancy page is closed to another stage', await page.getByText('This page is for pregnancy mode').count() > 0);
  await page.goto(`${site}/settings/#privacy`);
  await up(page);
  check('the part after # is kept', /^\/settings#privacy$/.test(await path(page)), await path(page));

  // History.
  await page.goto(`${site}/calendar`);
  await up(page);
  await page.getByRole('link', { name: 'Settings' }).click();
  await page.waitForFunction(() => location.pathname === '/settings');
  await button(page, 'Back').click();
  await page.waitForFunction(() => location.pathname === '/calendar');
  await page.goForward();
  await page.waitForFunction(() => location.pathname === '/settings');
  await page.waitForTimeout(500);
  check('Back, then the browser’s Forward', await button(page, 'Back').count() === 1);
  await page.reload();
  await up(page);
  check('reload keeps the page', (await path(page)) === '/settings');
  await button(page, 'Back').click();
  await page.waitForFunction(() => location.pathname === '/calendar');
  await page.getByRole('link', { name: 'Cycles' }).click();
  await page.waitForFunction(() => location.pathname === '/cycles');
  await page.goBack();
  await page.waitForFunction(() => location.pathname === '/calendar');
  check('tabs are in the browser’s history', true);

  // Hide.
  await button(page, 'Hide').click();
  await page.getByRole('dialog', { name: 'Calendar' }).waitFor();
  check('Hide covers everything', await page.getByText('Anju').count() === 0 && (await page.title()) === 'Calendar');
  await page.getByRole('button', { name: /Go to today|Today/ }).click();
  await page.getByText('About Hide').first().waitFor();
  await button(page, 'Got it').click();
  check('and is explained once', await page.evaluate(() => localStorage.getItem('thinkal.hideSeen')) === '1');
  await page.keyboard.press('Escape');
  await page.keyboard.press('Escape');
  await page.getByRole('dialog', { name: 'Calendar' }).waitFor();
  check('Esc twice hides', true);
  check('no errors, no outside requests', page.problems.length === 0, page.problems);

  // The splash: pictures taken all through a slow start, none of them empty.
  for (const [theme, lang] of [['light', 'en'], ['dark', 'ml']]) {
    page = await open({ colorScheme: theme === 'dark' ? 'light' : 'dark' });
    await loadSeed(page, { theme, lang });
    const cdp = await page.context().newCDPSession(page);
    await cdp.send('Emulation.setCPUThrottlingRate', { rate: 4 });
    await cdp.send('Network.enable');
    await cdp.send('Network.emulateNetworkConditions', { offline: false, latency: 60, downloadThroughput: 1_250_000, uploadThroughput: 500_000 });
    const frames = [];
    cdp.on('Page.screencastFrame', ({ data, sessionId }) => {
      frames.push(data);
      cdp.send('Page.screencastFrameAck', { sessionId }).catch(() => undefined);
    });
    const start = Date.now();
    await page.goto(`${site}/about`, { waitUntil: 'commit' });
    await page.waitForFunction(() => document.getElementById('splash'));
    await cdp.send('Page.startScreencast', { format: 'png', everyNthFrame: 1 });
    await up(page);
    const time = Date.now() - start;
    await page.waitForTimeout(800);
    await cdp.send('Page.stopScreencast');
    // The number of different colours in a picture, read by the browser itself.
    const colours = await page.evaluate(async (all) => {
      const out = [];
      for (const data of all) {
        const image = await createImageBitmap(new Blob([Uint8Array.from(atob(data), (c) => c.charCodeAt(0))], { type: 'image/png' }));
        const canvas = new OffscreenCanvas(90, 160);
        const g = canvas.getContext('2d');
        g.drawImage(image, 0, 0, 90, 160);
        const px = g.getImageData(0, 0, 90, 160).data;
        const seen = new Map();
        for (let i = 0; i < px.length; i += 4) seen.set((px[i] << 16) | (px[i + 1] << 8) | px[i + 2], (seen.get((px[i] << 16) | (px[i + 1] << 8) | px[i + 2]) ?? 0) + 1);
        const [ground] = [...seen].sort((a, b) => b[1] - a[1])[0];
        out.push([seen.size, ground.toString(16).padStart(6, '0')]);
      }
      return out;
    }, frames);
    const empty = colours.filter(([n]) => n < 4);
    const wrong = colours.filter(([, ground]) => theme === 'dark' ? ground > '400000' && !/^3|^2|^1/.test(ground) : !/^f/.test(ground));
    check(`${theme} start: ${frames.length} pictures in ${time} ms on a slow phone, none empty`, frames.length > 2 && empty.length === 0, empty);
    check(`${theme} start: always in her own theme`, wrong.length === 0, wrong);
  }

  // One visit is enough to open without a network afterwards.
  page = await open({ serviceWorkers: 'allow' });
  await loadSeed(page);
  await page.goto(site);
  await up(page);
  const kept = () => page.evaluate(async () => {
    const [name] = await caches.keys();
    return !!name && (await (await caches.open(name)).keys()).some((r) => /main\.dart\.(wasm|js)$/.test(r.url));
  });
  for (let i = 0; i < 60 && !(await kept()); i++) await page.waitForTimeout(500);
  check('the engine is kept after the first visit', await kept());
  await page.waitForTimeout(1000);
  await page.context().setOffline(true);
  await page.goto(`${site}/calendar`);
  await up(page);
  check('opens without a network after a single visit', true);

  // The old app's worker hands over to this one.
  use(oldBuild);
  page = await open({ serviceWorkers: 'allow' });
  await loadSeed(page);
  await page.goto(site);
  await page.evaluate(() => navigator.serviceWorker.ready);
  await page.waitForFunction(async () => (await caches.keys()).some((k) => k.startsWith('thinkal-')));
  await page.reload();
  const before = await page.evaluate(() => caches.keys());
  use(built);
  await page.reload();
  await page.getByText('New version ready.').waitFor({ timeout: 60_000 });
  check('people with the old app are told of the new one', true);
  await page.getByRole('button', { name: 'Refresh' }).click();
  await page.waitForFunction(() => document.querySelector('flt-semantics'), null, { timeout: 60_000 });
  await up(page);
  await page.waitForTimeout(1500);
  const after = await page.evaluate(() => caches.keys());
  check('Refresh opens it, and the old files are gone', after.length === 1 && after[0] !== before[0], { before, after });
  check('her data is there', (await dump(page)).records.length > 5 && await button(page, /Anju/).count() === 1);
  await page.reload();
  await up(page);
  await page.context().setOffline(true);
  await page.goto(`${site}/about`);
  await up(page);
  check('works with the network off', await page.getByText('Emergencies').count() > 0);
});
