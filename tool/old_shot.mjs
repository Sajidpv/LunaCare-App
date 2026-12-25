/* A picture of a screen of the web app, to compare with.
   node tool/old_shot.mjs /calendar/ out.png [width] [light|dark] [en|ml] [full] [patch.mjs]
   patch.mjs: `export default (data) => data`, to change the seed (stage, discreet...). */
import { pathToFileURL } from 'node:url';
import { NOW, oldBuild, run, site } from './e2e/common.mjs';
import { loadSeed } from './e2e/load_seed.mjs';
const [, , path = '/', out = '/tmp/old.png', width = '360', theme = 'light', lang = 'en', full = '', patch] = process.argv;
const change = patch ? (await import(pathToFileURL(patch).href)).default : (d) => d;
await run(async ({ page: open, use }) => {
  use(oldBuild);
  const page = await open({ viewport: { width: Number(width), height: width === '360' ? 740 : 900 }, reducedMotion: 'reduce', colorScheme: theme });
  await page.clock.setFixedTime(new Date(NOW));
  await loadSeed(page, { lang, theme }, change);
  await page.goto(site + path);
  await page.getByRole('heading', { level: 1 }).first().waitFor();
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(500);
  await page.screenshot({ path: out, fullPage: full === 'full' });
});
