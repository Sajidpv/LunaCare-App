/* One screenshot: node tool/e2e/shot.mjs /about out.png [width] [light|dark] [en|ml] [scale] */
import { check, NOW, run, site, up } from './common.mjs';
import { loadSeed } from './load_seed.mjs';
const [, , path = '/', out = '/tmp/lc-shot.png', width = '360', theme = 'light', lang = 'en', scale = '1'] = process.argv;
await run(async ({ page: open }) => {
  const page = await open({ viewport: { width: Number(width), height: width === '360' ? 740 : 900 }, deviceScaleFactor: Number(scale), reducedMotion: 'reduce', colorScheme: theme });
  await page.clock.setFixedTime(new Date(NOW));
  await loadSeed(page, { lang, theme });
  await page.goto(site + path);
  await up(page);
  await page.waitForTimeout(500);
  await page.screenshot({ path: out });
  check(`${path} without errors`, page.problems.length === 0, page.problems);
});
