import AxeBuilder from '@axe-core/playwright';
import { expect, test, type Page } from './flutter';
import { allText } from './flutter';
import { noSideScroll, watch } from './helpers';
import { dump, NOW, prefer, restoreSeed } from './seed';

test.beforeEach(async ({ page }) => {
  await page.clock.setFixedTime(new Date(NOW));
});

const check = async (page: Page, name: string) => {
  await noSideScroll(page);
  // The sheet fades in; contrast is measured once it has.
  await page.waitForTimeout(600);
  // With a sheet open, the dimmed page behind it is not what she is reading.
  const axe = new AxeBuilder({ page }).exclude('flt-text-editing-host');
  if (await page.getByRole('dialog').count()) axe.include('[role=dialog]');
  expect((await axe.analyze()).violations).toEqual([]);
  await page.screenshot({ path: `screenshots/contra-${name}.png`, fullPage: true });
};

async function choose(page: Page, method: string) {
  await page.goto('/method/');
  const yes = page.getByRole('button', { name: 'Yes' });
  const pick = page.getByTestId('method').getByRole('button', { name: /Choose method|Changed or stopped/ });
  await expect(yes.or(pick)).toBeVisible();
  if (await yes.isVisible()) await yes.click();
  await pick.click();
  await page.getByLabel('Method', { exact: true }).selectOption(method);
  await page.getByRole('dialog').getByLabel('Started on').fill('2026-10-01');
  await page.getByRole('dialog').getByRole('button', { name: 'Save' }).click();
  const later = page.getByRole('button', { name: 'Not now' });
  // The question comes up a frame after the sheet has gone.
  await later.waitFor({ timeout: 3000 }).then(() => later.click(), () => undefined);
}

test('a pill replaces the dates and the chance with its method line', async ({ page }) => {
  const problems = watch(page);
  await restoreSeed(page);
  await choose(page, 'pillPop');
  await expect(page.getByTestId('method')).toContainText('about 9 in 100');
  await page.goto('/');
  await expect(page.getByRole('heading', { level: 1 })).toContainText('no date is shown');
  await expect(page.getByTestId('method-line')).toContainText('about 9 in 100');
  expect(await allText(page.locator('body'))).not.toContain('chance of pregnancy');
  await check(page, 'today-pill-light');
  await prefer(page, 'en', 'dark');
  await page.goto('/');
  await expect(page.getByTestId('method-line')).toBeVisible();
  await check(page, 'today-pill-dark');
  await page.getByTestId('method-line').click();
  await expect(page).toHaveURL(/\/method$/);
  expect(problems).toEqual([]);
});

test('Copper T keeps levels, names them without a chance, and shows the urgent box', async ({ page }) => {
  const problems = watch(page);
  await restoreSeed(page);
  await choose(page, 'copper');
  await expect(page.getByTestId('urgent')).toContainText('same day');
  await check(page, 'method-copper-light');
  await page.goto('/');
  await expect(page.getByTestId('chance')).toContainText('without counting your method');
  await expect(page.getByTestId('chance')).not.toContainText('chance of pregnancy');
  await page.goto('/calendar/');
  await expect(page.getByTestId('date-2026-12-22')).toBeVisible();
  await check(page, 'calendar-copper-light');
  for (const lang of ['en', 'ml'] as const) {
    await prefer(page, lang, 'dark');
    await page.goto('/method/');
    await expect(page.getByTestId('urgent')).toBeVisible();
    await check(page, `method-copper-${lang}-dark`);
  }
  await page.setViewportSize({ width: 320, height: 700 });
  await noSideScroll(page);
  // The sheet fades in; contrast is measured once it has.
  await page.waitForTimeout(600);
  expect(problems).toEqual([]);
});

test('sex notes are off until added, then offer the steps after an unprotected day', async ({ page }) => {
  const problems = watch(page);
  await restoreSeed(page);
  await page.goto('/calendar/');
  await page.getByTestId('day-actions').getByRole('button', { name: /Log this day|Edit/ }).first().click();
  const sheet = page.getByRole('dialog').first();
  await expect(sheet.getByRole('button', { name: 'Unprotected' })).toHaveCount(0);
  await sheet.getByRole('button', { name: 'Add sex notes' }).click();
  await page.getByRole('button', { name: 'Yes' }).click();
  await page.getByRole('button', { name: 'Not now' }).click();
  await sheet.getByRole('button', { name: 'Unprotected' }).click();
  await check(page, 'log-sex-light');
  await sheet.getByRole('button', { name: 'Save' }).click();
  await page.goto('/');
  await page.getByRole('button', { name: 'Worried about pregnancy?' }).click();
  await expect(page.getByRole('dialog')).toContainText('the sooner it is used');
  await check(page, 'worried-light');
  await page.goto('/settings/#display');
  await page.locator('flt-semantics-host').getByRole('switch', { name: /Discreet/ }).or(page.locator('flt-semantics-host').getByRole('checkbox', { name: /Discreet/ })).click();
  // Leave the page only once the choice is stored.
  await expect.poll(async () => (await dump(page)).text).toContain('"discreet":true');
  await page.goto('/');
  await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
  await expect(page.getByTestId('worried')).toHaveCount(0);
  expect(await allText(page.locator('body'))).not.toMatch(/Worried|chance of pregnancy|Unprotected/);
  expect(problems).toEqual([]);
});
