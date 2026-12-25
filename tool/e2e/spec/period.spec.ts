/* Her reported cases: forms that must close on Save, what a calendar date offers, and the levels. */
import { expect, test, type Page } from './flutter';
import { allText } from './flutter';
import { onboard, watch } from './helpers';
import { dump, NOW } from './seed';

const start = async (page: Page, from = '2026-12-16', to = '2026-12-21') => {
  await page.clock.setFixedTime(new Date(NOW));
  await onboard(page, from, to);
};
/** Stored periods, as first..last day. */
const periods = async (page: Page) => {
  type Row = { payload: { p: { kind: string; value: { start: string; end?: string } } } };
  const rows = (await dump(page)).out.records as Row[];
  return rows.map((r) => r.payload.p).filter((p) => p.kind === 'periods')
    .map((p) => `${p.value.start}..${p.value.end ?? ''}`).sort();
};
const saved = (page: Page, list: string[]) => expect.poll(() => periods(page)).toEqual(list);
const dialog = (page: Page) => page.getByRole('dialog');
const save = (page: Page) => dialog(page).last().getByRole('button', { name: 'Save' }).click();
const day = (page: Page, date: string) => page.getByTestId(`date-${date}`);
const panel = (page: Page) => page.getByTestId('day-actions');
const HERS = '2026-12-16..2026-12-21';

test.describe('forms close on Save', () => {
  test('Today, started on another day', async ({ page }) => {
    await start(page);
    await page.getByRole('button', { name: 'Started on another day' }).click();
    await dialog(page).getByLabel('First day').fill('2026-11-18');
    await dialog(page).getByLabel(/Last day/).fill('2026-11-22');
    await save(page);
    await expect(dialog(page)).toHaveCount(0);
    await saved(page, ['2026-11-18..2026-11-22', HERS]);
  });

  test('Calendar: add a past period, then edit its end', async ({ page }) => {
    await start(page);
    await page.goto('/calendar/');
    await page.getByRole('button', { name: 'Add a past period' }).click();
    await dialog(page).getByLabel('First day').fill('2026-11-18');
    await dialog(page).getByLabel(/Last day/).fill('2026-11-22');
    await save(page);
    await expect(dialog(page)).toHaveCount(0);
    await page.getByTestId('past-periods').getByRole('button', { name: /November/ }).click();
    await dialog(page).getByLabel(/Last day/).fill('2026-11-23');
    await save(page);
    await expect(dialog(page)).toHaveCount(0);
    await saved(page, ['2026-11-18..2026-11-23', HERS]);
  });

  test('after the join question, and Esc on it keeps the form', async ({ page }) => {
    await start(page);
    await page.getByRole('button', { name: 'Started on another day' }).click();
    await dialog(page).getByLabel('First day').fill('2026-12-14');
    await dialog(page).getByLabel(/Last day/).fill('2026-12-15');
    await save(page);
    await expect(page.getByText('Join them into one?')).toBeVisible();
    await page.keyboard.press('Escape');
    await expect(dialog(page)).toHaveCount(1);
    await save(page);
    await page.getByRole('button', { name: 'Join into one' }).click();
    await expect(dialog(page)).toHaveCount(0);
    await saved(page, ['2026-12-14..2026-12-21']);
  });

  test('after the very-close question', async ({ page }) => {
    await start(page);
    await page.getByRole('button', { name: 'Started on another day' }).click();
    await dialog(page).getByLabel('First day').fill('2026-12-05');
    await dialog(page).getByLabel(/Last day/).fill('2026-12-07');
    await save(page);
    await page.getByRole('button', { name: 'A separate period' }).click();
    await expect(dialog(page)).toHaveCount(0);
    await saved(page, ['2026-12-05..2026-12-07', HERS]);
  });

  test('a day’s notes that start a period', async ({ page }) => {
    await start(page, '2026-12-05', '2026-12-09');
    await page.goto('/calendar/');
    await day(page, '2026-12-20').click();
    await page.getByRole('button', { name: 'Log this day' }).click();
    await dialog(page).getByRole('button', { name: 'Medium' }).click();
    await save(page);
    await page.getByRole('button', { name: 'Yes, a period started' }).click();
    await expect(dialog(page)).toHaveCount(0);
    await saved(page, ['2026-12-05..2026-12-09', '2026-12-20..']);
  });
});

test.describe('what a calendar date offers', () => {
  const offered = async (page: Page, date: string) => {
    await day(page, date).click();
    // The panel is redrawn with the next frame, not within the click.
    await page.waitForTimeout(400);
    await expect(panel(page)).toBeVisible();
    return panel(page).getByRole('button').allInnerTexts();
  };

  test('only the actions that fit the date', async ({ page }) => {
    await start(page);
    await page.goto('/calendar/');
    expect(await offered(page, '2026-12-05')).toEqual(['Log this day', 'Period started this day']);
    expect(await offered(page, '2026-12-16')).toEqual(['Log this day', 'Period ended this day', 'Change dates', 'Delete this period', 'Still bleeding: remove end date']);
    expect(await offered(page, '2026-12-21')).toEqual(['Log this day', 'Change dates', 'Delete this period', 'Still bleeding: remove end date']);
    expect(await offered(page, '2026-12-22')).toEqual(['Log this day', 'Period started this day', 'Period ended this day', 'Add a plan for this date']);
    expect(await offered(page, '2026-12-30')).toEqual(['Add a plan for this date']);
    await expect(page.getByText('Ovulation day (estimated)').first()).toBeVisible();
    await expect(page.getByTestId('day-details').getByText('Low does not mean safe')).toBeVisible();
  });

  test('start, then end on a later date, each with Undo', async ({ page }) => {
    await start(page, '2026-12-05', '2026-12-09');
    await page.goto('/calendar/');
    await day(page, '2026-12-21').click();
    await page.getByRole('button', { name: 'Period started this day' }).click();
    await saved(page, ['2026-12-05..2026-12-09', '2026-12-21..']);
    await expect(page.getByRole('button', { name: 'Undo' })).toBeVisible();
    await day(page, '2026-12-22').click();
    await page.getByRole('button', { name: 'Period ended this day' }).click();
    await saved(page, ['2026-12-05..2026-12-09', '2026-12-21..2026-12-22']);
    await page.getByRole('button', { name: 'Undo' }).click();
    await saved(page, ['2026-12-05..2026-12-09', '2026-12-21..']);
  });

  test('remove the end date, delete, and undo', async ({ page }) => {
    await start(page);
    await page.goto('/calendar/');
    await day(page, '2026-12-18').click();
    await page.getByRole('button', { name: 'Still bleeding: remove end date' }).click();
    await saved(page, ['2026-12-16..']);
    await page.getByRole('button', { name: 'Delete this period' }).click();
    await saved(page, []);
    await page.getByRole('button', { name: 'Undo' }).click();
    await saved(page, ['2026-12-16..']);
  });

  test('a start close to another asks first', async ({ page }) => {
    await start(page);
    await page.goto('/calendar/');
    await day(page, '2026-12-08').click();
    await page.getByRole('button', { name: 'Period started this day' }).click();
    await expect(page.getByRole('button', { name: 'A separate period' })).toBeVisible();
  });

  test('a plan for a future date starts on that date', async ({ page }) => {
    await start(page);
    await page.goto('/calendar/');
    await day(page, '2026-12-30').click();
    await page.getByRole('button', { name: 'Add a plan for this date' }).click();
    await expect(dialog(page).getByRole('button', { name: 'From, 30/12/2026' })).toBeVisible();
    await dialog(page).getByLabel('Name').fill('Trip');
    await save(page);
    await expect(dialog(page)).toHaveCount(0);
  });
});

test.describe('her next period and daily chance', () => {
  test('one likely date first, and the card opens the calendar', async ({ page }) => {
    const problems = watch(page);
    await start(page);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText('Next period around 13 January');
    const hero = page.getByTestId('hero-info');
    await expect(hero).toContainText('Could start between 6 and 20 January.');
    await expect(hero).toContainText('Estimate only');
    // Flutter draws what is inside a closed row only once it is open.
    await page.getByRole('button', { name: 'Estimate details' }).click();
    await expect(page.getByTestId('estimate-details')).toContainText('Usually lasts about 6 days.');
    // Today's chance has a card of its own, caution included.
    const chance = page.getByTestId('chance');
    await expect(chance).toContainText('Today: Low chance of pregnancy');
    await expect(chance).toContainText('Estimated ovulation: 30 December');
    await expect(chance).toContainText('Rough: assumes a 28-day cycle');
    await expect(chance).toContainText('Low does not mean safe. Do not use this to prevent pregnancy.');
    await page.screenshot({ path: 'screenshots/chance-today-360.png', fullPage: true });
    // A link of its own inside the card still goes to its own place.
    await chance.getByRole('link', { name: 'Enter your usual cycle length' }).click();
    await expect(page).toHaveURL(/settings/);
    await page.goto('/');
    await hero.getByRole('heading', { level: 1 }).click({ force: true });
    await expect(page).toHaveURL(/calendar/);
    await page.goto('/');
    await page.getByRole('link', { name: 'Open calendar' }).focus();
    await page.keyboard.press('Enter');
    await expect(page).toHaveURL(/calendar/);
    await expect(day(page, '2026-12-30')).toHaveAccessibleName(/Ovulation day/);
    await expect(day(page, '2026-12-28')).toHaveAccessibleName(/High chance/);
    await page.screenshot({ path: 'screenshots/chance-calendar-dec-360.png', fullPage: true });
    await page.emulateMedia({ colorScheme: 'dark' });
    await page.screenshot({ path: 'screenshots/chance-calendar-dec-dark-360.png', fullPage: true });
    await page.emulateMedia({ colorScheme: 'light' });
    await page.getByRole('button', { name: 'Next month' }).click();
    await expect(day(page, '2027-01-13')).toHaveAccessibleName(/Likely period day/);
    await expect(day(page, '2027-01-07')).toHaveAccessibleName(/Period could start/);
    await page.screenshot({ path: 'screenshots/chance-calendar-jan-360.png', fullPage: true });
    await page.getByRole('button', { name: 'Next month' }).click();
    await expect(day(page, '2027-02-10')).toHaveAccessibleName(/Likely period day/);
    await expect(day(page, '2027-02-02')).not.toHaveAccessibleName(/could start/);
    await day(page, '2027-02-02').click();
    await expect(page.getByTestId('day-details')).toContainText('Could start between 31 January and 20 February');
    expect(problems).toEqual([]);
  });

  test('Malayalam, and nothing about chance in discreet mode', async ({ page }) => {
    await start(page);
    await page.goto('/settings/#display');
    await page.locator('flt-semantics-host').getByRole('button', { name: 'മലയാളം' }).click();
    await expect(page.locator('html')).toHaveAttribute('lang', /^ml/);
    await expect.poll(async () => (await dump(page)).text).toContain('"lang":"ml"');
    await page.goto('/');
    await expect(page.getByTestId('chance')).toContainText('സുരക്ഷിതം എന്നല്ല');
    await page.screenshot({ path: 'screenshots/chance-today-360-ml.png', fullPage: true });
    await page.goto('/calendar/');
    await day(page, '2026-12-30').click();
    await page.screenshot({ path: 'screenshots/chance-calendar-360-ml.png', fullPage: true });
    await page.goto('/settings/#display');
    await page.locator('flt-semantics-host').getByRole('switch', { name: /^രഹസ്യ മോഡ്/ }).check();
    await expect.poll(async () => (await dump(page)).text).toContain('"discreet":true');
    for (const route of ['/', '/calendar/', '/cycles/']) {
      await page.goto(route);
      await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
      await expect(page.getByTestId('chance')).toHaveCount(0);
      await expect(page.getByTestId('chance-caution')).toHaveCount(0);
      expect(await allText(page.locator('body'))).not.toMatch(/chance|Ovulation/i);
    }
  });
});
