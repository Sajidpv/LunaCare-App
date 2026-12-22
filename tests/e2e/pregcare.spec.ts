/* Pregnancy pages, visits, contacts and medicines, on a made-up pregnant profile. */
import { gzipSync } from 'node:zlib';
import AxeBuilder from '@axe-core/playwright';
import { expect, test, type Page } from '@playwright/test';
import { noSideScroll, watch } from './helpers';
import { dump, NOW, prefer, seed } from './seed';

test.use({ serviceWorkers: 'block' });

const WEEKS = ['/weeks/', '/weeks/moves/', '/weeks/timer/', '/weeks/checks/', '/weeks/food/', '/weeks/labour/'];
const ALL = ['/', ...WEEKS, '/visits/', '/contacts/', '/kit/', '/settings/', '/doctor/'];

/** Week 30 by default. */
function pregnant(lmp = '2026-05-26') {
  const file = JSON.parse(seed());
  const id = file.data.profiles[0].id;
  Object.assign(file.data.profiles[0], { stage: 'pregnant', showFertile: false, pregnancy: { basis: 'lmp', date: lmp, startedOn: '2026-12-01' } });
  Object.assign(file.data, {
    contacts: [
      { id: 'c1', profileId: id, name: 'Suja', phone: '+91 98470 00000', role: 'asha' },
      { id: 'c2', profileId: id, name: 'Taluk Hospital', phone: '0484 2345678', role: 'hospital' },
    ],
    plans: [{ id: 'pv', profileId: id, title: 'Appointment', start: '2026-12-24', end: '2026-12-24', kind: 'appointment' }],
    visits: [{ id: 'v1', profileId: id, date: '2026-12-01', doctor: 'Dr Seedname', said: 'Seedsaid rest', tests: [{ name: 'Seedscan', done: false }], planId: 'pv' }],
    asks: [{ id: 'q1', profileId: id, list: 'asha', text: 'Seedaddress change', done: false, order: 1 }],
    ashaLog: [], movements: [], tightenings: [],
  });
  file.data.periods = [];
  file.data.logs = [];
  file.data.items.push({ id: 'k2', profileId: id, kind: 'medicine', name: 'Seed tablet B', times: [], when: 'asNeeded', for: 'pregnancy', prescriber: 'Dr Seedname' });
  return JSON.stringify(file);
}

async function start(page: Page, lmp?: string) {
  await page.clock.setFixedTime(new Date(NOW));
  await page.goto('/');
  await page.getByRole('button', { name: 'English' }).click();
  await page.getByRole('button', { name: 'Restore a backup instead' }).click();
  await page.locator('input[type=file]').setInputFiles({ name: 's.json', mimeType: 'application/json', buffer: Buffer.from(pregnant(lmp)) });
  await page.getByRole('button', { name: 'Replace all' }).click();
  await expect(page.getByTestId('when-to-call')).toBeVisible();
}
const heading = (page: Page) => expect(page.getByRole('heading', { level: 1 })).toBeVisible();
const stored = async (page: Page) => (await dump(page)).text;
const shot = async (page: Page, name: string) => {
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: `screenshots/${name}.png`, fullPage: true });
};

test('danger signs are in view at 200% text on every pregnancy page, en and ml', async ({ page }) => {
  test.setTimeout(120_000);
  const problems = watch(page);
  await start(page);
  for (const lang of ['en', 'ml'] as const) {
    await prefer(page, lang, 'light');
    for (const route of ['/', ...WEEKS]) {
      await page.goto(route);
      await heading(page);
      await page.addStyleTag({ content: 'html { font-size: 200% }' });
      const box = (await page.getByTestId('when-to-call').first().boundingBox())!;
      expect(box.y, `${lang} ${route} top`).toBeGreaterThanOrEqual(0);
      console.log(lang, route, Math.round(box.y), Math.round(box.height));
      expect(box.y, `${lang} ${route} in view`).toBeLessThan(600);
      if (lang === 'en') expect(box.y + box.height, `${lang} ${route} bottom`).toBeLessThanOrEqual(740);
      if (route === '/' && lang === 'ml') await page.screenshot({ path: 'screenshots/preg-today-360-ml-200pct.png' });
      await noSideScroll(page);
    }
  }
  await page.getByTestId('when-to-call').first().click();
  await expect(page.getByRole('dialog').locator('a[href="tel:108"]')).toBeVisible();
  await expect(page.getByRole('dialog').locator('a[href="tel:04842345678"]')).toBeVisible();
  expect(problems).toEqual([]);
});

for (const lang of ['en', 'ml'] as const) {
  for (const theme of ['light', 'dark'] as const) {
    test(`axe, width and screenshots ${lang} ${theme}`, async ({ page }) => {
      test.setTimeout(180_000);
      const problems = watch(page);
      const found: string[] = [];
      await page.emulateMedia({ reducedMotion: 'reduce', colorScheme: theme });
      await start(page);
      await prefer(page, lang, theme);
      for (const route of ALL) {
        await page.goto(route);
        await heading(page);
        await expect(page.locator('html')).toHaveAttribute('data-section', 'pregnancy');
        const { violations } = await new AxeBuilder({ page }).analyze();
        found.push(...violations.filter((v) => v.impact === 'serious' || v.impact === 'critical').map((v) => `${route}: ${v.id} ${v.nodes[0].target}`));
        await noSideScroll(page);
        const name = route === '/' ? 'today' : route.replace(/^\/|\/$/g, '').replace('/', '-');
        if (theme === 'light' || route === '/') await shot(page, `preg-${name}-360-${lang}-${theme}`);
      }
      expect(found).toEqual([]);
      expect(problems).toEqual([]);
    });
  }
}

test('first load JavaScript stays under 200 kB for a pregnant profile', async ({ page, context }) => {
  test.setTimeout(150_000);
  await start(page);
  const sizes: Record<string, number> = {};
  for (const lang of ['en', 'ml'] as const) {
    await prefer(page, lang, 'light');
    for (const route of ALL) {
      const fresh = await context.newPage();
      const bodies: Promise<Buffer>[] = [];
      await fresh.route(/\.txt(\?|$)/, (r) => r.abort());
      fresh.on('response', (r) => r.url().endsWith('.js') && bodies.push(r.body()));
      await fresh.goto(route, { waitUntil: 'networkidle' });
      sizes[`${lang} ${route}`] = Math.round((await Promise.all(bodies)).reduce((n, b) => n + gzipSync(b).length, 0) / 100) / 10;
      await fresh.close();
    }
  }
  console.log(JSON.stringify(sizes));
  expect(Object.entries(sizes).filter(([, kb]) => kb > 200)).toEqual([]);
});

test('movement notes: no path reassures, and taps survive a reload', async ({ page }) => {
  await start(page);
  await page.goto('/weeks/moves/');
  const contact = page.getByTestId('contact-now');
  for (const answer of ['No', 'Not sure']) {
    await page.getByRole('button', { name: 'Note the movements' }).click();
    await page.getByRole('button', { name: answer, exact: true }).click();
    await expect(contact).toContainText('Contact your hospital now.');
    await expect(page.getByRole('button', { name: 'Felt a movement' })).toHaveCount(0);
    await contact.getByRole('button', { name: 'Back' }).click();
  }
  await page.getByRole('button', { name: 'Note the movements' }).click();
  await page.getByRole('button', { name: 'Yes' }).click();
  await page.getByRole('button', { name: 'Finish' }).click();
  await expect(contact).toBeVisible();
  await contact.getByRole('button', { name: 'Back' }).click();
  await page.getByRole('button', { name: 'Note the movements' }).click();
  await page.getByRole('button', { name: 'Yes' }).click();
  await page.getByRole('button', { name: 'Felt a movement' }).click();
  await page.getByRole('button', { name: 'Felt a movement' }).click();
  await page.reload();
  await expect(page.getByText('10:40 am, 0 min, taps: 2')).toBeVisible();
});

test('timer survives reload and PIN lock, and keeps its alert', async ({ page }) => {
  test.setTimeout(120_000);
  // 38 weeks.
  await start(page, '2026-03-31');
  await page.goto('/weeks/timer/');
  const tap = page.getByRole('button', { name: /Tightening started|It stopped/ });
  await tap.click();
  await page.reload();
  await expect(tap).toHaveText('It stopped');
  await page.clock.setFixedTime(new Date(Date.parse(NOW) + 125_000));
  await page.reload();
  await expect(page.getByTestId('timer-alert')).toContainText('longer than 2 minutes');
  await tap.click();
  await page.getByRole('button', { name: /Delete the row/ }).click();
  await page.reload();
  await expect(page.getByTestId('timer-alert')).toContainText('longer than 2 minutes');

  await page.goto('/settings/#privacy');
  await page.getByRole('button', { name: 'Turn on a PIN' }).click();
  const sheet = page.getByRole('dialog');
  await sheet.getByRole('button', { name: 'Next' }).click();
  await sheet.getByLabel('New 6-digit PIN').fill('246810');
  await sheet.getByLabel('New PIN again').fill('246810');
  await sheet.getByRole('button', { name: 'Next' }).click();
  const code = (await sheet.getByTestId('recovery-code').textContent())!.trim();
  await sheet.getByLabel('Type the last 4 characters of the code').fill(code.replace(/[^0-9A-Z]/gi, '').slice(-4));
  await sheet.getByRole('button', { name: 'I have written it down' }).click();
  await expect(page.getByRole('status')).toContainText('PIN is on.', { timeout: 20_000 });
  const raw = await stored(page);
  for (const secret of ['Dr Seedname', '98470', 'Seedsaid', 'Seedscan', 'Suja']) expect(raw).not.toContain(secret);
  await page.goto('/weeks/timer/');
  await expect(page.getByText('Enter your PIN')).toBeVisible();
  await page.getByLabel('6-digit PIN').fill('246810');
  await expect(page.getByTestId('timer-alert')).toContainText('longer than 2 minutes', { timeout: 20_000 });
});

test('one tap hides baby pages; stopping removes every pregnancy page', async ({ page }) => {
  await start(page);
  await page.goto('/weeks/');
  await expect(page.getByText(/Average size/)).toBeVisible();
  await page.getByRole('button', { name: 'Hide these pages' }).click();
  await expect(page.getByRole('status')).toContainText('Hidden. You can turn this back on');
  await page.reload();
  await expect(page.getByText('These pages are hidden.')).toBeVisible();
  await page.goto('/');
  await expect(page.getByText('This week', { exact: true })).toHaveCount(0);
  await page.getByRole('button', { name: 'Stop pregnancy mode' }).click();
  const sheet = page.getByRole('dialog');
  await expect(sheet).toContainText('Remove upcoming pregnancy appointments?');
  await expect(sheet.getByRole('switch')).not.toBeChecked();
  await sheet.getByRole('button', { name: 'If this pregnancy has ended' }).click();
  await expect(page.getByRole('dialog')).toContainText('We are sorry.');
  for (const route of WEEKS) {
    await page.goto(route);
    await expect(page.getByRole('heading', { level: 1 })).toHaveText('This page is for pregnancy mode');
    await expect(page.getByTestId('when-to-call')).toHaveCount(0);
    // Nothing else but the top bar's Hide button.
    await expect(page.locator('main')).toHaveText('This page is for pregnancy modeHide');
  }
});

test('discreet mode uses plain names and no section colour', async ({ page }) => {
  await start(page);
  await page.goto('/settings/#display');
  await page.getByRole('switch', { name: /^Discreet mode/ }).check();
  await expect.poll(async () => stored(page)).toContain('"discreet":true');
  await page.goto('/');
  await expect(page.getByTestId('when-to-call')).toHaveText('Something feels wrong or different? Get help now');
  await expect(page.locator('html')).not.toHaveAttribute('data-section', /.+/);
  const main = await page.locator('main').innerText();
  expect(main).not.toMatch(/pregnan|baby|kick|labour|asha|doctor/i);
  await shot(page, 'preg-today-discreet-360');
});

test('contacts: nothing is sent or logged without a tap, and the message has no health data', async ({ page }) => {
  await start(page);
  await page.goto('/contacts/');
  await page.getByRole('button', { name: 'Prepare a message' }).first().click();
  await expect(page.getByRole('dialog').getByRole('switch')).not.toBeChecked();
  await page.getByRole('dialog').getByRole('button', { name: 'Next' }).click();
  await expect(page.getByRole('dialog').getByRole('textbox')).toHaveValue('Hello Suja, this is Anju. Could you please call or visit when you are free?');
  await page.getByRole('dialog').getByRole('button', { name: 'Close' }).click();
  await expect(page.getByRole('dialog')).toHaveCount(0);
  expect(await stored(page)).not.toContain('"kind":"ashaLog"');
});

test('visits: a next date makes one appointment, and data survives an immediate reload', async ({ page }) => {
  await start(page);
  await page.goto('/visits/');
  await page.getByRole('button', { name: 'Add a visit' }).click();
  const sheet = page.getByRole('dialog');
  await sheet.getByLabel('Reason').fill('Reload reason');
  await sheet.getByLabel('Next visit date').fill('2027-01-05');
  await sheet.getByRole('button', { name: 'Save' }).click();
  await expect(page.getByRole('status')).toContainText('Saved.');
  await page.reload();
  await expect(page.getByText('Reload reason')).toBeVisible();
  expect((await stored(page)).split('"start":"2027-01-05"')).toHaveLength(2);
});

test('medicines: add, record skipped and as needed, see history', async ({ page }) => {
  await start(page);
  await page.goto('/kit/');
  await page.getByRole('button', { name: 'Add medicine' }).click();
  const sheet = page.getByRole('dialog');
  await sheet.getByLabel('Name', { exact: false }).first().fill('Seed tablet C');
  await sheet.getByRole('button', { name: 'PCOS/PCOD (PMOS)' }).click();
  await sheet.getByRole('button', { name: 'Chosen weekdays' }).click();
  await sheet.getByRole('button', { name: 'Tue' }).click();
  await sheet.getByRole('button', { name: 'After food' }).click();
  await shot(page, 'med-sheet-360-en');
  await sheet.getByRole('button', { name: 'Save' }).click();
  await page.getByRole('button', { name: 'Skip Seed tablet C' }).click();
  await expect(page.getByText(/After food, Skipped/)).toBeVisible();
  await page.getByRole('button', { name: 'Took Seed tablet B now' }).click();
  await page.reload();
  await page.getByRole('button', { name: /Seed tablet C.*Tue/ }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'History' }).click();
  await expect(page.getByRole('dialog').last()).toContainText('Skipped');
  await page.goto('/doctor/');
  await expect(page.getByTestId('summary')).toContainText('prescribed by Dr Seedname');
  await expect(page.getByTestId('summary')).not.toContainText('Seedsaid');
  await page.getByRole('switch', { name: 'Doctor visits' }).check();
  await expect(page.getByTestId('summary')).toContainText('Seedsaid');
});
