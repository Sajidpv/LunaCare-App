/* Today's separate cards, trackers, the welcome questions and the repeat launch. */
import { expect, test, type Page } from './flutter';
import { said } from './flutter';
import { aboutHer, noSideScroll, watch } from './helpers';
import { dump, NOW, prefer, restoreSeed } from './seed';

test.beforeEach(async ({ page }) => {
  await page.clock.setFixedTime(new Date(NOW));
});

test('body signs, care rows and trackers on Today, en and ml', async ({ page }) => {
  const problems = watch(page);
  await restoreSeed(page);
  await expect(page.getByTestId('hero-info')).not.toContainText('chance of pregnancy');
  await expect(page.getByTestId('next-cycle')).toHaveCount(0);
  await expect(page.getByTestId('ovulation')).toHaveCount(0);
  const signs = page.getByTestId('body-card');
  await signs.getByRole('button', { name: 'Acne' }).click();
  await expect(signs.getByRole('button', { name: 'Acne' })).toHaveAttribute('aria-checked', 'true');
  await expect(page.getByTestId('for-you')).toBeVisible();
  await page.reload();
  await expect(signs.getByRole('button', { name: 'Acne' })).toHaveAttribute('aria-checked', 'true');
  for (const lang of ['en', 'ml'] as const) {
    await prefer(page, lang, 'light');
    await page.goto('/');
    await expect(page.getByTestId('chance-caution')).toBeVisible();
    await expect(page.getByTestId('trackers')).toBeVisible();
    await noSideScroll(page);
    await page.screenshot({ path: `screenshots/today-pcos-${lang}.png`, fullPage: true });
  }
  await page.getByTestId('trackers').getByRole('button').click();
  await expect(page.getByRole('dialog').getByRole('switch').first()).toBeVisible();
  await noSideScroll(page);
  await page.screenshot({ path: 'screenshots/today-trackers-ml.png' });
  expect(problems).toEqual([]);
});

test('installed repeat launch paints the app at once, offline too', async ({ page, context }) => {
  await restoreSeed(page);
  await page.evaluate(() => navigator.serviceWorker.ready.then(() => undefined));
  await page.reload();
  await expect.poll(() => page.evaluate(() => !!navigator.serviceWorker.controller)).toBe(true);
  await context.setOffline(true);
  await page.goto('/');
  await expect(page.getByRole('heading', { level: 1 })).toContainText('Next period around');
  // The page itself, before any script, already holds the outline and its styles.
  const html = await page.evaluate(() => fetch('/index.html').then((r) => r.text()));
  expect(html).toContain('id="splash"');
  expect(html).toContain('<style');
});

async function shots(page: Page, name: string) {
  for (const lang of ['en', 'ml'] as const) {
    await prefer(page, lang, 'light');
    await page.goto('/');
    await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
    await expect(page.getByTestId('trackers')).toBeVisible();
    await noSideScroll(page);
        await page.screenshot({ path: `screenshots/today-${name}-${lang}.png`, fullPage: true });
  }
  await prefer(page, 'en', 'light');
}

async function method(page: Page, value: string) {
  await page.goto('/method/');
  const yes = page.getByRole('button', { name: 'Yes' });
  const pick = page.getByTestId('method').getByRole('button', { name: /Choose method|Changed or stopped/ });
  await expect(yes.or(pick)).toBeVisible();
  if (await yes.isVisible()) await yes.click();
  await pick.click();
  await page.getByLabel('Method', { exact: true }).selectOption(value);
  await page.getByRole('dialog').getByLabel('Started on').fill('2026-10-01');
  await page.getByRole('dialog').getByRole('button', { name: 'Save' }).click();
  const later = page.getByRole('button', { name: 'Not now' });
  // The question comes up a frame after the sheet has gone.
  await later.waitFor({ timeout: 3000 }).then(() => later.click(), () => undefined);
}

test('a tracker turns off from Today without losing data; normal, copper T and pill', async ({ page }) => {
  test.setTimeout(90_000);
  await restoreSeed(page);
  await page.getByTestId('body-card').getByRole('button', { name: 'Acne' }).click();
  await page.getByTestId('trackers').getByRole('button').click();
  await page.getByRole('dialog').getByRole('switch', { name: /^Body signs/ }).click();
  await expect.poll(async () => (await dump(page)).text).toContain('"enabled":false');
  expect((await dump(page)).text).toContain('"acne":1');
  await page.goto('/');
  await expect(page.getByTestId('body-card')).toHaveCount(0);
  await shots(page, 'normal');
  await method(page, 'copper');
  await shots(page, 'copper');
  await method(page, 'pillPop');
  await shots(page, 'pill');
});

test('welcome: mandatory answers, optional ones, a PIN, and a second profile', async ({ page }) => {
  test.setTimeout(60_000);
  const problems = watch(page);
  await page.goto('/');
  await page.getByRole('button', { name: 'English' }).click();
  await expect(page.getByRole('button', { name: 'Skip' })).toHaveCount(0);
  const next = page.getByRole('button', { name: 'Continue' });
  await next.click();
  await next.click();
  await expect(page.getByText('Fill this to continue.')).toBeVisible();
  await aboutHer(page, 'Anju');
  await next.click();
  await expect(page.getByText('Fill this to continue.')).toBeVisible();
  await page.getByRole('button', { name: "I don't remember" }).click();
  await next.click();
  await page.getByRole('switch', { name: /PCOS/ }).click();
  await page.getByLabel('A medicine you take (Optional)').fill('Iron');
  await noSideScroll(page);
  await page.screenshot({ path: 'screenshots/welcome-more.png', fullPage: true });
  await next.click();
  await page.getByLabel('New 6-digit PIN (Optional)').fill('246810');
  await page.getByLabel('New PIN again (Optional)').fill('246810');
  await page.getByRole('button', { name: 'Start using LunaCare' }).click();
  const code = (await said(page.getByTestId('recovery-code'))).replace(/[^0-9A-Z]/gi, '');
  await page.getByLabel('Type the last 4 characters of the code').fill(code.slice(-4));
  await page.getByRole('button', { name: 'I have written it down' }).click();
  await expect(page.getByTestId('body-card')).toBeVisible({ timeout: 20_000 });
  expect((await dump(page)).text).not.toContain('Iron');
  await page.getByRole('button', { name: /Anju/ }).click();
  const sheet = page.getByRole('dialog');
  await sheet.getByRole('button', { name: 'Add a profile' }).click();
  await sheet.getByLabel('Name or nickname').fill('Devi');
  const add = sheet.getByRole('button', { name: 'Add', exact: true });
  await sheet.getByLabel('Birth month').selectOption('2');
  await sheet.getByLabel('Birth year').selectOption('2000');
  await expect(add).toBeDisabled();
  await sheet.getByRole('button', { name: "I don't remember" }).click();
  await add.click();
  await expect(page.getByRole('button', { name: /Devi/ })).toBeVisible();
  expect(problems).toEqual([]);
});
