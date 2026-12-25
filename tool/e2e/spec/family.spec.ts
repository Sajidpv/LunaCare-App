/* Family profiles, first periods, family check, colour scopes and the safety line. */
import AxeBuilder from '@axe-core/playwright';
import { expect, test, type Page } from './flutter';
import { allText } from './flutter';
import { section } from './flutter';
import { noSideScroll, watch } from './helpers';
import { NOW, seed } from './seed';

test.beforeEach(async ({ page }) => {
  await page.clock.setFixedTime(new Date(NOW));
  await page.emulateMedia({ reducedMotion: 'reduce' });
});

function familySeed(prefs: Record<string, unknown> = {}, active = 'seed-p') {
  const file = JSON.parse(seed());
  const [me] = file.data.profiles;
  const plain = { ...me, bodySigns: undefined };
  file.data.profiles = [
    { ...me, relation: 'me' },
    { ...plain, id: 'girl', name: 'Diya', relation: 'daughter', stage: 'firstPeriods', birthYear: 2015, birthMonth: 3, showFertile: false, puberty: { discharge: '2026-10', breast: '2025-02' } },
    { ...plain, id: 'preg', name: 'Meera', relation: 'sister', stage: 'pregnant', showFertile: false, pregnancy: { basis: 'lmp', date: '2026-09-15', startedOn: '2026-12-01' } },
  ];
  file.data.prefs = { ...file.data.prefs, activeProfileId: active, ...prefs };
  return JSON.stringify(file);
}

async function restore(page: Page, file: string) {
  await page.goto('/');
  await page.getByRole('button', { name: 'English' }).click();
  await page.getByRole('button', { name: 'Restore a backup instead' }).click();
  await page.locator('input[type=file]').setInputFiles({ name: 'family.json', mimeType: 'application/json', buffer: Buffer.from(file) });
  await page.getByRole('button', { name: 'Replace all' }).click();
  await expect(page.getByRole('navigation')).toBeVisible();
}

const shot = async (page: Page, name: string, full = true) => {
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: `screenshots/new-${name}.png`, fullPage: full });
};
const axe = async (page: Page, where: string) => {
  const { violations } = await new AxeBuilder({ page }).exclude('flt-text-editing-host').analyze();
  expect(violations.filter((v) => v.impact === 'serious' || v.impact === 'critical').map((v) => `${where} ${v.id} ${v.nodes[0].target} ${v.nodes[0].html}`)).toEqual([]);
};
const h1 = (page: Page) => page.getByRole('heading', { level: 1 });
const themeColors = (page: Page) =>
  page.locator('meta[name="theme-color"]').evaluateAll((all) => all.map((m) => (m as HTMLMetaElement).content.toUpperCase()));

test('overview, family check, share preview and the safety line', async ({ page }) => {
  const problems = watch(page);
  await restore(page, familySeed());
  await expect(page.getByTestId('safety')).toContainText('Do not use it to prevent pregnancy');

  await page.getByRole('button', { name: /Anju/ }).click();
  const sheet = page.getByRole('dialog');
  await expect(sheet.getByRole('listitem')).toHaveCount(3);
  await expect(sheet.getByText('First period may start around April')).toBeVisible();
  await expect(sheet.getByText(/Week 14, day 0/)).toBeVisible();
  await expect(sheet.getByText('Anyone with the PIN sees every profile.')).toBeVisible();
  await expect(sheet.getByTestId('safety')).toBeVisible();
  await shot(page, 'switcher-360', false);
  await axe(page, 'switcher');
  await sheet.getByRole('button', { name: 'Add a profile' }).click();
  await sheet.getByRole('button', { name: 'Mother' }).click();
  await expect(sheet.getByText('Add their data only with their knowledge.')).toBeVisible();
  await shot(page, 'add-profile-360', false);
  await page.keyboard.press('Escape');

  await page.getByRole('link', { name: 'Calendar', exact: true }).click();
  await expect(page.getByTestId('safety').first()).toBeVisible();
  await page.getByRole('button', { name: 'Check for the family' }).click();
  await sheet.getByLabel('Event name').fill('Cousin wedding');
  await sheet.getByLabel('From').fill('2027-01-03');
  await sheet.getByLabel('To', { exact: true }).fill('2027-01-04');
  const results = sheet.getByTestId('family-results');
  await expect(results.getByRole('listitem')).toHaveCount(3);
  await expect(results).toContainText('Likely to overlap');
  await expect(results).toContainText('Pack pads and spare underwear.');
  await expect(results).toContainText('Pregnant: no period is expected.');
  await expect(sheet.getByTestId('safety')).toBeVisible();
  await shot(page, 'family-check-360', false);
  await axe(page, 'family check');
  await sheet.getByRole('button', { name: 'Share', exact: true }).click();
  // The browser's hidden box is filled only once it has the focus.
  await sheet.getByRole('textbox').click();
  await expect(sheet.getByRole('textbox')).toHaveValue(/Anju: Likely to overlap[\s\S]*prevent pregnancy/);
  await sheet.getByRole('textbox').fill('only this');
  // Not Escape: two of those in a row is the Hide gesture. Closing the preview goes back.
  await sheet.getByRole('button', { name: 'Close' }).click();
  await expect(sheet.getByTestId('family-results')).toBeVisible();
  await sheet.getByRole('button', { name: 'Close' }).last().click();
  await expect(sheet).toHaveCount(0);

  await page.getByRole('button', { name: 'Check for the family' }).click();
  await sheet.getByLabel('Event name').fill('Cousin wedding');
  await sheet.getByLabel('From').fill('2027-01-03');
  await sheet.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByRole('button', { name: /Cousin wedding.*Pack for: Anju/ })).toBeVisible();
  await noSideScroll(page);
  await shot(page, 'calendar-family-360');

  for (const route of ['/', '/cycles/']) {
    await page.goto(route);
    await expect(page.getByTestId('safety').first()).toBeVisible();
  }
  expect(problems).toEqual([]);
});

test('discreet mode hides the overview and family check, and stays neutral', async ({ page }) => {
  await restore(page, familySeed({ discreet: true }, 'girl'));
  await section(page).toBe('');
  await page.getByRole('button', { name: /Diya/ }).click();
  await expect(page.getByRole('dialog')).toBeVisible();
  // Each profile's line is part of its row's name, so it is looked for by its words.
  expect(await allText(page.getByRole('dialog'))).not.toMatch(/Week 14|First period may|Next period/);
  await page.keyboard.press('Escape');
  await page.getByRole('link', { name: 'Calendar', exact: true }).click();
  await expect(page.getByTestId('date-2026-12-22')).toBeVisible();
  await expect(page.getByText('Family check')).toHaveCount(0);
});

for (const theme of ['light', 'dark'] as const) {
  test(`first periods and colour scopes, ${theme}`, async ({ page }) => {
    const problems = watch(page);
    await page.emulateMedia({ colorScheme: theme, reducedMotion: 'reduce' });
    const pick = (light: string, dark: string) => (theme === 'light' ? light : dark);
    await restore(page, familySeed({}, 'girl'));
    await expect(h1(page)).toContainText('First period may start around April');
    await section(page).toBe('first');
    await expect.poll(async () => (await themeColors(page))[theme === 'light' ? 0 : 1]).toBe(pick('#EDF9F8', '#0B2122'));
    await expect(page.getByTestId('safety')).toContainText('it can be wrong');
    await expect(page.getByText('Fertile days')).toHaveCount(0);
    await noSideScroll(page);
    await shot(page, `first-en-${theme}-360`);
    await axe(page, 'first');
    await page.getByRole('button', { name: 'Add or update signs' }).click();
    await shot(page, `first-signs-${theme}-360`, false);
    await axe(page, 'signs sheet');
    await page.keyboard.press('Escape');

    // The stage colours the other screens too, and survives navigation.
    await page.getByRole('link', { name: 'Calendar', exact: true }).click();
    await section(page).toBe('first');
    await axe(page, 'first calendar');
    // Hide is neutral.
    await page.getByRole('button', { name: 'Hide' }).click();
    await section(page).toBe('');
    await page.getByRole('button', { name: 'Today' }).click();

    // Her first period moves her to normal tracking.
    await page.goto('/');
    await page.getByRole('button', { name: 'First period started today' }).click();
    await expect(h1(page)).toHaveText('Period, day 1');
    await expect(page.getByRole('status')).toContainText('Saved');
    await page.reload();
    await expect(h1(page)).toHaveText('Period, day 1');
    await expect(page.getByTestId('safety')).toContainText('it can be wrong');

    const switchTo = async (current: RegExp, next: RegExp) => {
      await page.getByRole('button', { name: current }).click();
      await page.getByRole('dialog').getByRole('button', { name: next }).click();
      await expect(page.getByRole('dialog')).toHaveCount(0);
    };
    await switchTo(/Profile: Diya/, /Meera/);
    await section(page).toBe('pregnancy');
    await expect.poll(async () => (await themeColors(page))[theme === 'light' ? 0 : 1]).toBe(pick('#FFF3EA', '#281408'));
    await expect(page.getByTestId('safety')).toContainText("doctor's dates");
    await shot(page, `pregnancy-${theme}-360`);
    await axe(page, 'pregnancy');

    await switchTo(/Profile: Meera/, /Anju/);
    await section(page).toBe('');
    for (const route of ['signs', 'food', 'movement']) {
      await page.goto(`/${route}/`);
      await section(page).toBe('pcos');
      await expect(h1(page)).toBeVisible();
      await shot(page, `pcos-${route}-${theme}-360`);
      await axe(page, route);
    }
    await page.getByRole('link', { name: 'Today', exact: true }).click();
    await section(page).toBe('');
    await expect.poll(async () => (await themeColors(page))[theme === 'light' ? 0 : 1]).toBe(pick('#FFF0F5', '#241019'));
    expect(problems).toEqual([]);
  });
}

test('first periods and family check in Malayalam', async ({ page }) => {
  await restore(page, familySeed({ lang: 'ml' }, 'girl'));
  await expect(page.locator('html')).toHaveAttribute('lang', /^ml/);
  await expect(h1(page)).toContainText('ആദ്യ ആർത്തവം');
  await noSideScroll(page);
  await shot(page, 'first-ml-360');
  await page.goto('/calendar/');
  await page.getByRole('button', { name: 'കുടുംബത്തിനായി നോക്കുക' }).click();
  await page.getByRole('dialog').getByRole('button', { name: /dd\/mm\/yyyy/ }).first().fill('2027-01-03');
  await expect(page.getByTestId('family-results')).toBeVisible();
  await shot(page, 'family-check-ml-360', false);
  await page.keyboard.press('Escape');
  await page.getByRole('button', { name: /Diya/ }).click();
  await expect(page.getByRole('dialog').getByRole('listitem')).toHaveCount(3);
  await shot(page, 'switcher-ml-360', false);
});
