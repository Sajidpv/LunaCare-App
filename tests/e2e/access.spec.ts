import AxeBuilder from '@axe-core/playwright';
import { expect, test, type Page } from '@playwright/test';
import { noSideScroll, watch } from './helpers';
import { dump, NOW, prefer, restoreSeed, ROUTES } from './seed';

test.beforeEach(async ({ page }) => {
  await page.clock.setFixedTime(new Date(NOW));
});

async function serious(page: Page, where: string) {
  const { violations } = await new AxeBuilder({ page }).analyze();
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

test('keyboard: every control on Today is reachable and shows focus', async ({ page }) => {
  await restoreSeed(page);
  await page.goto('/');
  await ready(page);
  const total = await page.locator('button:visible:enabled, a[href]:visible').count();
  const seen = new Set<string>();
  const unringed: string[] = [];
  for (let i = 0; i < total + 10; i++) {
    await page.keyboard.press('Tab');
    const el = await page.evaluate(() => {
      const a = document.activeElement as HTMLElement | null;
      if (!a || a === document.body) return null;
      const s = getComputedStyle(a);
      const all = Array.from(document.querySelectorAll('button, a, input, select, textarea'));
      return { id: `${all.indexOf(a)}`, label: a.textContent || a.getAttribute('aria-label'), ring: s.outlineStyle !== 'none' && parseFloat(s.outlineWidth) > 0, tag: a.tagName };
    });
    if (!el) continue;
    seen.add(el.id);
    if (!el.ring && el.tag !== 'INPUT') unringed.push(String(el.label));
  }
  expect(unringed).toEqual([]);
  expect(seen.size).toBeGreaterThanOrEqual(total);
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
  await expect(page.locator('main [data-blossom]')).toBeVisible();
  await page.goto('/settings/#display');
  await page.getByRole('switch', { name: /^Discreet mode/ }).check();
  await expect.poll(async () => (await dump(page)).text).toContain('"discreet":true');
  await page.goto('/');
  await ready(page);
  await expect(page.locator('main [data-blossom]')).toBeHidden();
  expect(await page.locator('body').innerText()).not.toMatch(/\bperiod|bleeding|\bflow\b/i);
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
    const text = await page.locator('body').innerText();
    expect(text, route).not.toContain('Meal ideas');
    expect(text, route).not.toContain('Strength A');
  }
});
