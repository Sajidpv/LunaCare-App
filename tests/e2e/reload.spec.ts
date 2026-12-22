/* A tap that the screen shows as saved must survive a reload made at once, with no wait. */
import { expect, test, type Page } from '@playwright/test';
import { dump, NOW, restoreSeed } from './seed';

const RUNS = 60;
const ticks = async (page: Page) => (await dump(page)).text.split('"time":"10:40"').length - 1;

test(`${RUNS} taps, each followed by a reload with no wait`, async ({ page }) => {
  test.setTimeout(300_000);
  await page.clock.setFixedTime(new Date(NOW));
  await restoreSeed(page);
  await page.goto('/');
  const water = page.getByRole('button', { name: 'Add Water now' });
  await expect(water).toBeVisible();
  let lost = 0;
  for (let i = 0; i < RUNS; i++) {
    const before = await ticks(page);
    await water.click();
    await page.reload();
    await expect(water).toBeVisible();
    if ((await ticks(page)) !== before + 1) lost++;
  }
  console.log(`lost ${lost} of ${RUNS}`);
  expect(lost).toBe(0);
});

test(`${RUNS} taps with the reload called in the same task as the tap`, async ({ page }) => {
  test.setTimeout(300_000);
  await page.clock.setFixedTime(new Date(NOW));
  await restoreSeed(page);
  await page.goto('/');
  const water = page.getByRole('button', { name: 'Add Water now' });
  await expect(water).toBeVisible();
  let lost = 0;
  for (let i = 0; i < RUNS; i++) {
    const before = await ticks(page);
    const loaded = page.waitForEvent('load');
    await water.evaluate((button: HTMLButtonElement) => {
      button.click();
      location.reload();
    });
    await loaded;
    await expect(water).toBeVisible();
    if ((await ticks(page)) !== before + 1) lost++;
  }
  console.log(`same task: lost ${lost} of ${RUNS}`);
  expect(lost).toBe(0);
});
