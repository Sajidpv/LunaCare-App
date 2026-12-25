import { expect, test } from './flutter';
import { aboutHer, finishWelcome, noSideScroll, onboard, watch } from './helpers';
import { dump } from './seed';

test.beforeEach(async ({ page }) => {
  await page.clock.setFixedTime(new Date('2026-12-22T10:40:00+05:30'));
});

test('onboard, log, see the estimate, keep it over a reload', async ({ page }) => {
  const problems = watch(page);
  await onboard(page, '2026-12-05', '2026-12-09');
  await expect(page.getByRole('img', { name: /Today is day 18/ })).toBeVisible();

  // One tap logs a period start, and Undo takes it back.
  await page.getByRole('button', { name: 'Period started today' }).click();
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Period, day 1');
  await page.getByRole('button', { name: 'Undo' }).click();
  await expect(page.getByRole('heading', { level: 1 })).toContainText('Next period around');
  await page.getByRole('button', { name: 'Period started today' }).click();
  // The write is sent with the tap; this reads it back from the database.
  await expect.poll(async () => (await dump(page)).text).toContain('"start":"2026-12-22"');
  await page.reload();
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Period, day 1');
  await expect(page.getByRole('button', { name: 'Period ended today' })).toBeVisible();

  // Quick log.
  await page.getByRole('button', { name: 'Pain', exact: true }).click();
  await page.getByRole('button', { name: 'Mild' }).click();

  // A list item is logged with its time in one tap and survives a reload.
  await page.getByRole('button', { name: 'Add Water now' }).click();
  await expect(page.getByRole('status')).toContainText('Water, 10:40 am');
  await expect.poll(async () => (await dump(page)).text).toContain('"time":"10:40"');
  await page.reload();
  await page.getByRole('link', { name: 'Calendar', exact: true }).click();
  await expect(page.getByRole('button', { name: /10:40 am\s*Water/ })).toBeVisible();
  await expect(page.getByText('Mild')).toBeVisible();

  // Clash check.
  await page.getByRole('button', { name: 'Add a plan', exact: true }).click();
  const sheet = page.getByRole('dialog');
  await sheet.getByLabel('Name').fill('Kochi trip');
  await sheet.getByLabel('From').fill('2027-01-02');
  await sheet.getByLabel('To', { exact: true }).fill('2027-01-04');
  // The web suite expects 'Likely to overlap' here, but with the cycle now 24 days long the web
  // app itself answers 'Unlikely' (checked against its build): the same is expected of this one.
  await expect(sheet.getByRole('group', { name: /^Unlikely to overlap/ })).toBeVisible();
  await sheet.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByRole('button', { name: /Kochi trip/ })).toBeVisible();
  await noSideScroll(page);
  expect(problems).toEqual([]);
});

test('a length is put within its limits when the box is left, not as it is typed', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('button', { name: 'English' }).click();
  await page.getByRole('button', { name: 'Continue' }).click();
  await aboutHer(page, 'Anju');
  const cycle = page.getByLabel('Usual days from one period to the next (optional)');
  const period = page.getByLabel('Usual period length (days) (optional)');
  await cycle.fill('28');
  await expect(cycle).toHaveValue('28');
  await period.fill('40');
  await expect(period).toHaveValue('40');
  await page.keyboard.press('Tab');
  // The box shows it at once; the browser's hidden input is told when it has the focus again.
  await period.click();
  await expect(period).toHaveValue('14');
  await cycle.fill('3');
  await page.keyboard.press('Tab');
  // The box shows it at once; the browser's hidden input is told when it has the focus again.
  await cycle.click();
  await expect(cycle).toHaveValue('15');
});

test('body signs stay absent until opted in, and teens see no weight or meals', async ({ page }) => {
  const problems = watch(page);
  await onboard(page, '2026-12-05', '2026-12-09');
  await page.goto('/signs/');
  await expect(page.getByText('Body signs is off.')).toBeVisible();

  await page.getByRole('button', { name: /Track body signs/ }).click();
  const sheet = page.getByRole('dialog');
  await sheet.getByRole('group', { name: 'Are you 18 or older?' }).getByRole('button', { name: 'No' }).click();
  await sheet.getByRole('button', { name: 'Turn on' }).click();
  await expect(page.getByText(/Irregular periods, spots and mood changes/)).toBeVisible();
  await page.getByRole('button', { name: 'Fill in this week' }).click();
  await expect(sheet.getByRole('group', { name: /Acne/ })).toBeVisible();
  for (const label of ['Weight (kg)', 'Waist (cm)']) await expect(sheet.getByLabel(label)).toHaveCount(0);
  await expect(sheet.getByText('What happened most days')).toHaveCount(0);
  await expect(sheet.getByText('Hair thinning')).toHaveCount(0);
  await sheet.getByRole('button', { name: 'Close' }).last().click();
  await page.goto('/');
  await page.getByRole('button', { name: 'More' }).click();
  await expect(page.getByRole('dialog').getByLabel('Weight (kg)')).toHaveCount(0);
  expect(problems).toEqual([]);
});

test('pregnancy mode hides food, tracking and period buttons', async ({ page }) => {
  await page.goto('/');
  await page.getByRole('button', { name: 'English' }).click();
  await page.getByRole('button', { name: 'Continue' }).click();
  await page.getByRole('button', { name: "I'm pregnant" }).click();
  await aboutHer(page, 'Anju');
  await page.getByLabel('First day of last period').fill('2026-09-15');
  await finishWelcome(page);
  await expect(page.getByRole('heading', { level: 1 })).toHaveText('Week 14, day 0');
  await expect(page.getByText(/contact your doctor or hospital now/)).toBeVisible();
  await expect(page.getByRole('button', { name: 'Period started today' })).toHaveCount(0);
  await expect(page.getByText('Pad change')).toHaveCount(0);
});
