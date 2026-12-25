/* SPEC-CUP §9.8 and SPEC-EXTRA §6.8: what she uses, the cup guide, pill pack, perimenopause, picker. */
import AxeBuilder from '@axe-core/playwright';
import { expect, test, type Page } from './flutter';
import { noSideScroll, watch } from './helpers';
import { prefer, restoreSeed } from './seed';

test.use({ viewport: { width: 360, height: 740 }, actionTimeout: 8_000 });

const shot = async (page: Page, name: string) => {
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: `screenshots/modes-${name}.png`, fullPage: true });
};
/** At the top of a sheet or screen, as she sees it. */
const view = async (page: Page, name: string) => {
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: `screenshots/modes-${name}.png` });
};
const dialog = (page: Page) => page.getByRole('dialog').last();
/** Restores at the seed's own date (it has entries up to then), then moves the clock. */
const at = async (page: Page, day: string) => {
  await page.clock.setFixedTime(new Date('2026-12-22T10:40:00+05:30'));
  await restoreSeed(page);
  await page.clock.setFixedTime(new Date(`${day}T10:40:00+05:30`));
};
/** The seed's last period is over, so she says one started today. */
const startPeriod = async (page: Page) => {
  await page.goto('/');
  await page.getByRole('button', { name: /started today/i }).first().click();
};
const whatIUse = async (page: Page, products: string[], adult: 'Yes' | 'No') => {
  await page.goto('/settings/');
  await page.getByRole('button', { name: 'Cycle settings' }).click();
  await page.getByRole('button', { name: 'Edit: What I use' }).click();
  for (const p of products) await dialog(page).getByRole('button', { name: p, exact: true }).click();
  await dialog(page).getByRole('button', { name: adult, exact: true }).click();
  await dialog(page).getByRole('button', { name: 'Save' }).click();
  await expect(page.getByTestId('what-i-use')).toContainText(products.join(', '));
  await page.goto('/settings/#cycle');
};

test('pad and cup: log both, undo, and it stays after a reload', async ({ page }) => {
  const problems = watch(page);
  await at(page, '2026-12-22');
  await whatIUse(page, ['Pad', 'Menstrual cup'], 'Yes');
  await startPeriod(page);
  const row = page.getByRole('button', { name: 'Add Changed now' });
  await expect(row).toBeVisible();
  for (const product of [/pad/i, /cup/i]) {
    await row.click();
    if (product.source === 'pad') await view(page, 'which-one');
    await dialog(page).getByRole('button', { name: product }).first().click();
  }
  await shot(page, 'today-logged');
  await page.getByRole('button', { name: 'Undo' }).click();
  await page.reload();
  await expect(page.getByTestId('change-status')).toContainText('Pad changed');
  await shot(page, 'today-after-reload');
  await noSideScroll(page);
  expect(problems).toEqual([]);
});

test('the cup card opens the guide, and she can say she uses a cup', async ({ page }) => {
  await at(page, '2026-12-12');
  await whatIUse(page, ['Pad'], 'Yes');
  await page.goto('/');
  // It is the last of at most two notices, so the backup and install ones are put away first.
  await expect(page.getByRole('button', { name: 'Dismiss' }).first()).toBeVisible();
  while (await page.getByRole('button', { name: 'Dismiss' }).count()) {
    await page.getByRole('button', { name: 'Dismiss' }).first().click({ timeout: 2000 }).catch(() => undefined);
    await page.waitForTimeout(500);
  }
  const card = page.getByTestId('cup-card');
  await expect(card).toBeVisible();
  await shot(page, 'cup-card');
  await card.getByRole('link').click();
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Menstrual cup guide');
  await expect(page.getByRole('link', { name: 'Call 112' })).toBeVisible();
  await view(page, 'guide');
  await page.getByRole('button', { name: 'I use a cup now' }).click();
  await page.goto('/kit/');
  await expect(page.getByTestId('what-i-use')).toContainText('Menstrual cup');
});

test('under 18: no card, and a plain page about products', async ({ page }) => {
  await at(page, '2026-12-12');
  await whatIUse(page, ['Pad'], 'No');
  await page.goto('/');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await expect(page.getByTestId('cup-card')).toHaveCount(0);
  await page.goto('/cup/');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Period products, explained');
  await shot(page, 'neutral');
});

for (const lang of ['en', 'ml'] as const) {
  for (const theme of ['light', 'dark'] as const) {
    test(`guide, perimenopause and picker pass axe (${lang} ${theme})`, async ({ page }) => {
      test.setTimeout(90_000);
      const problems = watch(page);
      await page.emulateMedia({ reducedMotion: 'reduce', colorScheme: theme });
      await at(page, '2026-12-22');
      await whatIUse(page, ['Pad', 'Menstrual cup'], 'Yes');
      await page.getByTestId('peri-settings').getByRole('switch').or(page.getByTestId('peri-settings').getByRole('checkbox')).click();
      await prefer(page, lang, theme);
      const found: string[] = [];
      const axe = async (where: string) => {
        const { violations } = await new AxeBuilder({ page }).exclude('flt-text-editing-host').analyze();
        found.push(...violations.filter((v) => v.impact === 'serious' || v.impact === 'critical').map((v) => `${where}: ${v.id} ${v.nodes[0].target}`));
        await noSideScroll(page);
      };
      for (const route of ['/', '/settings/#cycle', '/kit/', '/cycles/', '/cup/', '/calendar/']) {
        await page.goto(route);
        await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
        await page.waitForLoadState('networkidle');
        await axe(route);
        if (theme === 'light' || route === '/') await shot(page, `${route === '/' ? 'today' : route.replace(/[/#]/g, '')}-${lang}-${theme}`);
      }
      await page.goto('/');
      await page.getByRole('button', { name: lang === 'en' ? 'More' : /^(കൂടുതൽ|കൂടുതല്‍)$/ }).click();
      await view(page, `log-${lang}-${theme}`);
      await dialog(page).getByRole('button', { name: lang === 'en' ? 'All symptoms' : /എല്ലാ/ }).click();
      await dialog(page).getByRole('button', { expanded: false }).first().click();
      await axe('picker');
      await view(page, `picker-${lang}-${theme}`);
      expect(found).toEqual([]);
      expect(problems).toEqual([]);
    });
  }
}

test('pill pack: add one, see its day, at 320 px too', async ({ page }) => {
  const problems = watch(page);
  await at(page, '2026-12-22');
  await page.goto('/kit/');
  await page.getByRole('button', { name: 'Add medicine' }).click();
  await dialog(page).getByLabel('Name', { exact: true }).fill('My pill');
  await dialog(page).getByRole('button', { name: 'Contraception' }).click();
  await dialog(page).getByLabel('First day of your current pack').fill('2026-12-20');
  await view(page, 'pack-form');
  await dialog(page).getByRole('button', { name: 'Save' }).click();
  // Asked, never switched on by itself.
  await dialog(page).getByRole('button', { name: 'Cancel' }).click();
  await expect(page.locator('[role=main]')).toContainText('Day 3 of 28');
  await shot(page, 'pack-kit');
  await page.setViewportSize({ width: 320, height: 700 });
  await noSideScroll(page);
  expect(problems).toEqual([]);
});

test('the cup guide opens without a network', async ({ page, context }) => {
  await at(page, '2026-12-22');
  await page.evaluate(() => navigator.serviceWorker.ready);
  await page.reload();
  await context.setOffline(true);
  await page.goto('/cup/');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Period products, explained');
});
