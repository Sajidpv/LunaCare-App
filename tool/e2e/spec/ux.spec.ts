import { expect, test, type Page } from './flutter';
import { allText } from './flutter';
import { noSideScroll, watch } from './helpers';
import { dump, NOW, restoreSeed } from './seed';

test.beforeEach(async ({ page }) => {
  await page.clock.setFixedTime(new Date(NOW));
});

const h1 = (page: Page) => page.getByRole('heading', { level: 1 });
const stored = async (page: Page) => (await dump(page)).text;

test('a period that ends today is never offered as starting today', async ({ page }) => {
  const problems = watch(page);
  await restoreSeed(page);
  const start = page.getByRole('button', { name: 'Period started today' });
  await start.click();
  await page.getByRole('button', { name: 'Period ended today' }).click();
  await expect(page.getByTestId('ended-today')).toBeVisible();
  await expect(start).toHaveCount(0);
  await page.reload();
  await expect(page.getByTestId('ended-today')).toBeVisible();
  await expect(start).toHaveCount(0);
  await page.getByRole('button', { name: 'Still bleeding' }).click();
  await expect(page.getByTestId('ended-today')).toHaveCount(0);
  await expect(page.getByRole('button', { name: 'Period ended today' })).toBeVisible();
  await expect(start).toHaveCount(0);
  expect(problems).toEqual([]);
});

async function askDaily(page: Page) {
  await page.goto('/settings/#display');
  await page.getByRole('switch', { name: /once a day/ }).check();
  await expect.poll(() => stored(page)).toContain('"checkInAuto":true');
}

test('check-in: in view on a small phone, asks once a day, and can be turned off', async ({ page }) => {
  await page.setViewportSize({ width: 360, height: 640 });
  await restoreSeed(page);
  const button = page.getByRole('button', { name: /^Check in: \d+ of \d+ left/ });
  await expect(button).toBeInViewport({ ratio: 1 });
  await button.click();
  const sheet = page.getByRole('dialog', { name: 'How is today?' });
  await expect(sheet).toBeVisible();
  await page.keyboard.press('Escape');
  await expect(sheet).toHaveCount(0);

  await askDaily(page);
  await page.goto('/');
  await expect(sheet).toBeVisible();
  await sheet.getByRole('button', { name: 'Not now' }).click();
  await expect.poll(() => stored(page)).toContain('"checkin":"2026-12-22"');
  await page.reload();
  await expect(button).toBeVisible();
  await page.waitForTimeout(500);
  await expect(sheet).toHaveCount(0);

  await page.clock.setFixedTime(new Date('2026-12-23T10:00:00+05:30'));
  await page.reload();
  await expect(sheet).toBeVisible();
  // Offered on the first appearance only.
  await expect(sheet.getByRole('button', { name: 'Don\'t ask again' })).toHaveCount(0);
});

test('check-in: "Don\'t ask again" sticks, and discreet mode never asks', async ({ page }) => {
  await restoreSeed(page);
  await askDaily(page);
  await page.goto('/');
  const sheet = page.getByRole('dialog', { name: 'How is today?' });
  await sheet.getByRole('button', { name: 'Don\'t ask again' }).click();
  await expect.poll(() => stored(page)).toContain('"checkInAuto":false');

  await askDaily(page);
  await page.getByRole('switch', { name: /^Discreet mode/ }).check();
  await expect.poll(() => stored(page)).toContain('"discreet":true');
  await page.clock.setFixedTime(new Date('2026-12-24T10:00:00+05:30'));
  await page.goto('/');
  await expect(h1(page)).toBeVisible();
  await page.waitForTimeout(600);
  await expect(page.getByRole('dialog')).toHaveCount(0);
});

test('inner pages have a back button, also opened directly and offline', async ({ page, context }) => {
  await restoreSeed(page);
  await page.evaluate(() => navigator.serviceWorker.ready);
  await page.reload();
  await context.setOffline(true);
  const back = page.getByRole('button', { name: 'Back', exact: true });
  for (const [route, parent] of [['/about/', '/settings/'], ['/cup/', '/settings/'], ['/doctor/', '/cycles/'], ['/learn/', '/'], ['/daily/', '/']] as const) {
    await page.goto(route);
    await back.click();
    await expect(page, route).toHaveURL(new RegExp(`:\\d+${parent.replace(/(?<=.)\/$/, '')}$`));
  }
  await page.goto('/settings/');
  await page.getByTestId('row-privacy').click();
  await expect(h1(page)).toHaveText('Privacy and lock');
  await back.click();
  await expect(page.getByTestId('row-privacy').getByRole('button')).toBeFocused();
  // The phone's own back does the same.
  await page.getByTestId('row-display').click();
  await expect(h1(page)).toHaveText('Language and display');
  await page.goBack();
  await expect(page.getByTestId('row-display')).toBeVisible();
});

test('profile settings are read until Edit; Save validates and Cancel discards', async ({ page }) => {
  await restoreSeed(page);
  await page.goto('/settings/#profile');
  const view = page.locator('flt-semantics-host');
  await expect(view.getByRole('textbox')).toHaveCount(0);
  await expect(view).toContainText('Anju');
  await view.getByRole('button', { name: 'Edit' }).click();
  const name = view.getByLabel('Name of this profile');
  await name.fill('');
  await view.getByRole('button', { name: 'Save' }).click();
  await expect.poll(() => allText(view)).toContain('Enter a name.');
  await name.fill('Meera');
  await page.getByRole('button', { name: 'Back', exact: true }).click();
  await expect(page.getByRole('status')).toContainText('Changes not saved yet.');
  await page.getByRole('button', { name: 'Go back' }).click();
  await expect(name).toHaveValue('Meera');
  await view.getByRole('button', { name: 'Cancel' }).click();
  await expect(view).toContainText('Anju');
  await view.getByRole('button', { name: 'Edit' }).click();
  await name.fill('Meera');
  await view.getByRole('button', { name: 'Save' }).click();
  await expect(view.getByRole('textbox')).toHaveCount(0);
  await expect.poll(() => stored(page)).toContain('"name":"Meera"');
});

test('health notes, insights, past periods, cup guide and Learn are there', async ({ page }) => {
  const problems = watch(page);
  await restoreSeed(page);
  await expect(page.getByTestId('health')).toContainText('This is not a diagnosis');
  // Said once on Today (hero and chance card); the two sections live on Cycles.
  await expect(page.getByTestId('chance')).toContainText('Estimated ovulation');
  await page.goto('/cycles/');
  await expect(page.getByTestId('next-cycle')).toBeVisible();
  await expect(page.getByTestId('ovulation')).toBeVisible();
  await expect(page.getByTestId('insights')).toBeVisible();
  await noSideScroll(page);
  await page.goto('/calendar/');
  await expect(page.getByTestId('past-periods').getByRole('button', { name: 'Add a past period' })).toBeVisible();
  // Her age is not answered for the cup yet: the plain page, with the question.
  await page.goto('/cup/');
  await expect(h1(page)).toHaveText('Period products, explained');
  await page.getByRole('button', { name: 'Edit: What I use' }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Yes', exact: true }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Save' }).click();
  await expect(h1(page)).toHaveText('Menstrual cup guide');
  await expect(page.locator('[role=main]')).toContainText('Can stay in for up to 12 hours, day or night.');
  await page.goto('/learn/');
  await expect(h1(page)).toHaveText('Learn');
  await expect(page.locator('[role=main]')).toContainText('Not yet reviewed by a clinician');
  expect(problems).toEqual([]);
});
