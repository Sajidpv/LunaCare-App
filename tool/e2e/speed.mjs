/* What a first visit downloads and how long until the first real frame: an ordinary phone
   (processor 4 times slower than this computer) on 4G (9 Mbit/s, 60 ms). */
import { check, NOW, run, site, up } from './common.mjs';
import { loadSeed } from './load_seed.mjs';

const LIMIT_KB = Number(process.env.LIMIT_KB ?? 4000);
await run(async ({ page: open }) => {
  for (const lang of ['en', 'ml']) {
    const page = await open();
    await loadSeed(page, { lang });
    const cdp = await page.context().newCDPSession(page);
    await cdp.send('Emulation.setCPUThrottlingRate', { rate: 4 });
    await cdp.send('Network.enable');
    await cdp.send('Network.setCacheDisabled', { cacheDisabled: true });
    await cdp.send('Network.emulateNetworkConditions', { offline: false, latency: 60, downloadThroughput: 1_125_000, uploadThroughput: 500_000 });
    const names = new Map();
    const sizes = {};
    cdp.on('Network.responseReceived', (e) => names.set(e.requestId, new URL(e.response.url).pathname));
    cdp.on('Network.loadingFinished', (e) => { sizes[names.get(e.requestId)] = Math.round(e.encodedDataLength / 1024); });
    const start = Date.now();
    await page.goto(`${site}/`, { waitUntil: 'commit' });
    await page.waitForFunction(() => document.getElementById('splash'));
    const splash = Date.now() - start;
    await up(page);
    const first = Date.now() - start;
    const total = Object.values(sizes).reduce((a, b) => a + b, 0);
    console.log(lang, JSON.stringify(Object.fromEntries(Object.entries(sizes).filter(([, kb]) => kb > 9))));
    check(`${lang}: splash after ${splash} ms, app after ${first} ms, ${total} kB (limit ${LIMIT_KB})`, total <= LIMIT_KB);
  }
});
