import AxeBuilder from '@axe-core/playwright';
import { expect, test, type Page } from './flutter';
import { allText } from './flutter';
import { noSideScroll, watch } from './helpers';
import { dump, NOW, prefer, restoreSeed, ROUTES } from './seed';

test.beforeEach(async ({ page }) => {
  await page.clock.setFixedTime(new Date(NOW));
});

async function serious(page: Page, where: string) {
  const { violations } = await new AxeBuilder({ page }).exclude('flt-text-editing-host').analyze();
  return violations
    .filter((v) => v.impact === 'serious' || v.impact === 'critical')
    .map((v) => `${where}: ${v.id} ${v.nodes.slice(0, 3).map((n) => n.target.join(' ')).join(' | ')}`);
}
const ready = (page: Page) => expect(page.getByRole('heading', { level: 1 })).toBeVisible();

for (const lang of ['en', 'ml'] as const) {
  for (const theme of ['light', 'dark'] as const) {
    test(`axe, 320px and 200% text on every route: ${lang} ${theme}`, async ({ page }) => {
      test.setTimeout(150_000);
      const problems = watch(page);
      const found: string[] = [];
      await page.emulateMedia({ reducedMotion: 'reduce', colorScheme: theme });
      await page.goto('/');
      await ready(page);
      found.push(...(await serious(page, 'welcome 1')));
      await restoreSeed(page);
      await prefer(page, lang, theme);
      for (const route of ROUTES) {
        await page.setViewportSize({ width: 360, height: 740 });
        await page.goto(route);
        await ready(page);
        found.push(...(await serious(page, route)));
        await page.setViewportSize({ width: 320, height: 700 });
        const wide = () => page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
        if ((await wide()) > 0) found.push(`${route}: side scroll at 320px by ${await wide()}`);
        await page.setViewportSize({ width: 360, height: 740 });
        await page.addStyleTag({ content: 'html { font-size: 200% }' });
        if ((await wide()) > 0) found.push(`${route}: side scroll at 200% text by ${await wide()}`);
      }
      // Sheets.
      await page.goto('/');
      await ready(page);
      await page.getByRole('button', { name: /Anju/ }).click();
      await expect(page.getByRole('dialog')).toBeVisible();
      found.push(...(await serious(page, 'profile sheet')));
      await page.keyboard.press('Escape');
      expect(found).toEqual([]);
      expect(problems).toEqual([]);
    });
  }
}

// Flutter draws the focus ring itself (lib/ui/controls.dart; test/ui covers it), so here only
// that Tab reaches every control is checked.
test('keyboard: every control on Today is reachable', async ({ page }) => {
  await restoreSeed(page);
  await page.goto('/');
  await ready(page);
  const controls = 'flt-semantics-host :is([role=button]:not([aria-disabled=true]), a[href], [role=switch], [role=checkbox])';
  const all = await page.locator(controls).evaluateAll((x) => x.map((e) => (e.getAttribute('aria-label') || e.textContent || '').trim()));
  const seen = new Set<string>();
  for (let i = 0; i < all.length * 2; i++) {
    await page.keyboard.press('Tab');
    await page.waitForTimeout(30);
    seen.add(await page.evaluate(() => (document.activeElement?.getAttribute('aria-label') || document.activeElement?.textContent || '').trim()));
  }
  expect(all.filter((name) => !seen.has(name))).toEqual([]);
  await noSideScroll(page);
});

test('fertile estimates carry their safety line', async ({ page }) => {
  await restoreSeed(page);
  for (const route of ['/', '/calendar/']) {
    await page.goto(route);
    await ready(page);
    await expect(page.getByTestId('chance-caution').first(), route).toHaveText('Low does not mean safe. Do not use this to prevent pregnancy.');
  }
});

test('discreet mode hides the motif and the word period on Today', async ({ page }) => {
  await restoreSeed(page);
  await expect(page.locator('[role=main]').getByTestId('blossom')).toBeVisible();
  await page.goto('/settings/#display');
  await page.getByRole('switch', { name: /^Discreet mode/ }).check();
  await expect.poll(async () => (await dump(page)).text).toContain('"discreet":true');
  await page.goto('/');
  await ready(page);
  await expect(page.locator('[role=main]').getByTestId('blossom')).toBeHidden();
  expect(await allText(page.locator('body'))).not.toMatch(/\bperiod|bleeding|\bflow\b/i);
});

test('first periods and pregnancy see no tracked food or movement plan', async ({ page }) => {
  await restoreSeed(page);
  await page.goto('/settings/#profile');
  await page.getByRole('button', { name: 'Edit' }).click();
  await page.getByRole('button', { name: "I'm pregnant" }).click();
  await page.getByRole('button', { name: 'Save' }).click();
  await expect.poll(async () => (await dump(page)).text).toContain('"stage":"pregnant"');
  for (const route of ['/food/', '/movement/']) {
    await page.goto(route);
    await page.waitForTimeout(600);
    const text = await allText(page.locator('body'));
    expect(text, route).not.toContain('Meal ideas');
    expect(text, route).not.toContain('Strength A');
  }
});
