/* JavaScript downloaded on a cold load of each route, gzipped, including lazy chunks. */
import { gzipSync } from 'node:zlib';
import { expect, test } from '@playwright/test';
import { NOW, restoreSeed, ROUTES } from './seed';

test.use({ serviceWorkers: 'block' });

test('first load JavaScript is at most 200 kB gzip on every route, en and ml', async ({ page, context }) => {
  test.setTimeout(120_000);
  await page.clock.setFixedTime(new Date(NOW));
  const sizes: Record<string, number> = {};
  const measure = async (route: string) => {
    const fresh = await context.newPage();
    const bodies: Promise<Buffer>[] = [];
    // Without route data there is no link prefetching, which happens after the page is up.
    await fresh.route(/\.txt(\?|$)/, (r) => r.abort());
    fresh.on('response', (r) => r.url().endsWith('.js') && bodies.push(r.body()));
    await fresh.goto(route, { waitUntil: 'networkidle' });
    const kb = Math.round((await Promise.all(bodies)).reduce((n, b) => n + gzipSync(b).length, 0) / 100) / 10;
    await fresh.close();
    return kb;
  };
  sizes['en /welcome/'] = await measure('/welcome/');
  await restoreSeed(page);
  for (const lang of ['en', 'ml']) {
    await page.goto('/settings/#display');
    await page.locator('#display').getByRole('button', { name: lang === 'ml' ? 'മലയാളം' : 'English' }).click();
    await expect(page.locator('html')).toHaveAttribute('lang', lang);
    for (const route of ROUTES) sizes[`${lang} ${route}`] = await measure(route);
  }
  console.log(JSON.stringify(sizes));
  expect(Object.entries(sizes).filter(([, kb]) => kb > 200)).toEqual([]);
});
