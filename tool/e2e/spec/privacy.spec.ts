import { readFile } from 'node:fs/promises';
import { expect, test, type Page } from './flutter';
import { allText } from './flutter';
import { said } from './flutter';
import { watch } from './helpers';
import { dump, NOW, restoreSeed, ROUTES } from './seed';

test.beforeEach(async ({ page }) => {
  await page.clock.setFixedTime(new Date(NOW));
});

const h1 = (page: Page) => page.getByRole('heading', { level: 1 });

async function turnOnPin(page: Page, pin: string) {
  await page.goto('/settings/#privacy');
  await page.getByRole('button', { name: 'Turn on a PIN' }).click();
  const sheet = page.getByRole('dialog');
  await sheet.getByRole('button', { name: 'Next' }).click();
  await sheet.getByLabel('New 6-digit PIN').fill(pin);
  await sheet.getByLabel('New PIN again').fill(pin);
  await sheet.getByRole('button', { name: 'Next' }).click();
  const code = (await said(sheet.getByTestId('recovery-code'))).trim();
  await sheet.getByLabel('Type the last 4 characters of the code').fill(code.replace(/[^0-9A-Z]/gi, '').slice(-4));
  await sheet.getByRole('button', { name: 'I have written it down' }).click();
  await expect(page.getByRole('status')).toContainText('PIN is on.', { timeout: 20_000 });
  return code;
}

test('PIN: locked after reload, wrong then right, recovery, and nothing readable at rest', async ({ page }) => {
  test.setTimeout(90_000);
  const problems = watch(page);
  await restoreSeed(page);
  expect((await dump(page)).text).toContain('Anju');
  const code = await turnOnPin(page, '271828');

  const { out, text } = await dump(page);
  expect(out.records?.length ?? Object.values(out).flat().length).toBeGreaterThan(5);
  for (const secret of ['Anju', 'Quiet seed note', 'Iron tablet', 'Temple visit', '2026-12-05', '2026-12-21', '2027-01-03']) {
    expect(text).not.toContain(secret);
  }

  await page.reload();
  await expect(page.getByText('Enter your PIN')).toBeVisible();
  await expect(page.getByText('Anju')).toHaveCount(0);
  await page.getByLabel('6-digit PIN').fill('000000');
  await expect(page.getByText('That PIN is not right.')).toBeVisible({ timeout: 20_000 });
  await page.getByLabel('6-digit PIN').fill('271828');
  await expect(h1(page)).toBeVisible({ timeout: 20_000 });

  await page.reload();
  await page.getByRole('button', { name: 'Forgot PIN' }).click();
  await page.getByLabel('Recovery code').fill(code);
  await page.getByLabel('New 6-digit PIN').fill('314159');
  await page.getByLabel('New PIN again').fill('314159');
  await page.getByRole('button', { name: 'Next' }).click();
  const next = (await said(page.getByTestId('recovery-code'))).trim();
  expect(next).not.toBe(code);
  await page.getByLabel('Type the last 4 characters of the code').fill(next.replace(/[^0-9A-Z]/gi, '').slice(-4));
  await page.getByRole('button', { name: 'I have written it down' }).click();
  await expect(h1(page)).toBeVisible({ timeout: 20_000 });
  await page.reload();
  await page.getByLabel('6-digit PIN').fill('314159');
  await expect(h1(page)).toBeVisible({ timeout: 20_000 });
  expect(problems).toEqual([]);
});

async function backup(page: Page, passphrase?: string) {
  // A fresh load each time: going to the same #view would keep the switch as it was left.
  await page.goto('/');
  await page.goto('/settings/#backup');
  const block = page.locator('flt-semantics-host');
  if (passphrase) await block.getByLabel('Passphrase (at least 10 characters)').fill(passphrase);
  else await block.getByRole('switch', { name: 'Save without a passphrase' }).check();
  const download = page.waitForEvent('download');
  await block.getByRole('button', { name: 'Make a backup' }).click();
  return readFile(await (await download).path(), 'utf8');
}

async function deleteAll(page: Page) {
  await page.goto('/settings/#erase');
  await page.locator('flt-semantics-host').getByRole('button', { name: 'Delete all data' }).click();
  const sheet = page.getByRole('dialog');
  await sheet.getByLabel('Type DELETE to continue').fill('DELETE');
  await sheet.getByRole('button', { name: 'Next' }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Delete all data' }).click();
  await expect(page.getByRole('button', { name: 'English' })).toBeVisible();
}

/** The data of a plain backup, without what legitimately differs between two exports. */
function contents(file: string) {
  const { data } = JSON.parse(file);
  delete data.prefs.lastBackupAt;
  for (const value of Object.values(data)) {
    if (Array.isArray(value)) value.sort((a, b) => a.id.localeCompare(b.id));
  }
  return data;
}

test('backup, delete everything, restore: the same data; delete all empties IndexedDB', async ({ page }) => {
  test.setTimeout(90_000);
  const problems = watch(page);
  await restoreSeed(page);
  const before = await backup(page);
  const sealed = await backup(page, 'a long test passphrase');
  expect(sealed).not.toContain('Anju');

  await deleteAll(page);
  const empty = await dump(page);
  for (const [store, rows] of Object.entries(empty.out)) {
    if (store !== 'meta') expect(rows, store).toEqual([]);
  }
  for (const secret of ['Anju', 'Quiet seed note', 'Iron tablet', '2026-12-05', 'seed-p']) expect(empty.text).not.toContain(secret);

  await page.getByRole('button', { name: 'English' }).click();
  await page.getByRole('button', { name: 'Restore a backup instead' }).click();
  await page.locator('input[type=file]').setInputFiles({ name: 'b.json', mimeType: 'application/json', buffer: Buffer.from(sealed) });
  await page.getByLabel('Passphrase of this file').fill('a long test passphrase');
  await page.getByRole('button', { name: 'Open' }).click();
  await page.getByRole('button', { name: 'Replace all' }).click();
  await expect(h1(page)).toContainText('Next period around');
  expect(contents(await backup(page))).toEqual(contents(before));
  expect(problems).toEqual([]);
});

test('Hide covers with an ordinary calendar, by button and by Esc twice', async ({ page }) => {
  await restoreSeed(page);
  await page.getByRole('button', { name: 'Hide' }).click();
  const cover = page.getByRole('dialog', { name: 'Calendar' });
  await expect(cover).toBeVisible();
  await expect(page).toHaveTitle('Calendar');
  expect(await allText(cover)).not.toMatch(/period|bleed|Anju|Thinkal|LunaCare|fertile/i);
  await expect(cover.getByTestId('blossom')).toHaveCount(0);
  await page.keyboard.press('Escape');
  await page.keyboard.press('Escape');
  await expect(cover).toBeVisible();
  await cover.getByRole('button', { name: 'Today' }).click();
  await expect(page.getByRole('dialog', { name: 'About Hide' })).toBeVisible();
  await page.getByRole('button', { name: 'Got it' }).click();
  await page.keyboard.press('Escape');
  await page.keyboard.press('Escape');
  await expect(cover).toBeVisible();
});

test('every route opens offline, in both languages, with no outside requests', async ({ page, context }) => {
  test.setTimeout(90_000);
  const problems = watch(page);
  await restoreSeed(page);
  await page.evaluate(() => navigator.serviceWorker.ready);
  // Playwright's fixed clock also empties the browser's list of loaded files, which the app uses
  // to keep the engine after a first visit (shell.mjs checks that one). A reload keeps it here.
  await page.reload();
  await context.setOffline(true);
  for (const route of ROUTES) {
    await page.goto(route);
    await expect(h1(page), route).toBeVisible();
    await page.reload();
    await expect(h1(page), route).toBeVisible();
  }
  await page.goto('/settings/#display');
  await page.locator('flt-semantics-host').getByRole('button', { name: 'മലയാളം' }).click();
  await expect(page.locator('html')).toHaveAttribute('lang', /^ml/);
  for (const route of ROUTES) {
    await page.goto(route);
    await expect(h1(page), route).toBeVisible();
    await expect(page.locator('html')).toHaveAttribute('lang', /^ml/);
  }
  // Onboarding too, and a lazily loaded sheet.
  await page.goto('/welcome/');
  await expect(h1(page)).toBeVisible();
  await page.goto('/');
  await page.getByRole('button', { name: /Anju/ }).click();
  await expect(page.getByRole('dialog')).toBeVisible();
  expect(problems).toEqual([]);
});

test('manifest and icons are served', async ({ page, request }) => {
  await page.goto('/');
  const manifest = await (await request.get('/manifest.webmanifest')).json();
  expect(manifest).toMatchObject({ name: 'LunaCare', short_name: 'LunaCare', display: 'standalone', theme_color: '#FFF0F5', background_color: '#FFF0F5' });
  for (const icon of manifest.icons) expect((await request.get(icon.src)).ok()).toBe(true);
  const session = await page.context().newCDPSession(page);
  await page.evaluate(() => navigator.serviceWorker.ready);
  const { errors } = await session.send('Page.getAppManifest');
  expect(errors).toEqual([]);
});
