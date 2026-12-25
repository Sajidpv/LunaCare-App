/*
 * The data of someone who already uses the Next.js build opens in this one, on the same
 * address, and the other way round. Also writes test/fixtures/compat.json for the unit tests.
 * Needs: tool/build_web.sh first, and the Next.js build in /home/claude/period-app/out.
 */
import { readFile, writeFile } from 'node:fs/promises';
import { built, check, dump, NOW, old, oldBuild, run, site, up } from './common.mjs';

const PASS = 'a long test passphrase';
const { seed } = await import('./seed.mjs');

await run(async ({ page: newPage, use }) => {
  use(oldBuild);
  const page = await newPage();
  await page.clock.setFixedTime(new Date(NOW));
  await page.goto(site);
  await page.getByRole('button', { name: 'English' }).click();
  await page.getByRole('button', { name: 'Restore a backup instead' }).click();
  await page.locator('input[type=file]').setInputFiles({ name: 'seed.json', mimeType: 'application/json', buffer: Buffer.from(seed()) });
  await page.getByRole('button', { name: 'Replace all' }).click();
  await page.getByRole('heading', { level: 1 }).getByText('Next period around').waitFor();
  const plain = await dump(page);

  // A sealed backup made by the old app.
  await page.goto(`${site}/settings/#backup`);
  await page.locator('#backup').getByLabel('Passphrase (at least 10 characters)').fill(PASS);
  const download = page.waitForEvent('download');
  await page.locator('#backup').getByRole('button', { name: 'Make a backup' }).click();
  const backup = await readFile(await (await download).path(), 'utf8');

  // Without a PIN.
  use(built);
  await page.goto(`${site}/about/`);
  await up(page);
  check('plain data opens: old address with a last slash, straight to the page', await page.getByText('About', { exact: false }).count() > 0);
  await page.goto(`${site}/calendar/`);
  await up(page);
  check('the profile name is read', await page.getByRole('button', { name: /Anju/ }).count() === 1);
  check('opening changes no record', JSON.stringify((await dump(page)).records) === JSON.stringify(plain.records));

  // With a PIN set by the old app.
  use(oldBuild);
  await page.goto(`${site}/settings/#privacy`);
  await page.reload();
  await page.getByRole('button', { name: 'Turn on a PIN' }).click();
  const sheet = page.getByRole('dialog');
  await sheet.getByRole('button', { name: 'Next' }).click();
  await sheet.getByLabel('New 6-digit PIN').fill('271828');
  await sheet.getByLabel('New PIN again').fill('271828');
  await sheet.getByRole('button', { name: 'Next' }).click();
  const code = (await sheet.getByTestId('recovery-code').textContent()).trim();
  await sheet.getByLabel('Type the last 4 characters of the code').fill(code.slice(-4));
  await sheet.getByRole('button', { name: 'I have written it down' }).click();
  await page.getByText('PIN is on.').first().waitFor({ timeout: 30_000 });
  const sealed = await dump(page);
  await writeFile(new URL('../../test/fixtures/compat.json', import.meta.url), JSON.stringify({
    note: 'Made by tool/e2e/compat.mjs with the Next.js build. Invented data.', pin: '271828', code, passphrase: PASS, plain, sealed, backup,
  }));

  use(built);
  await page.goto(`${site}/calendar`);
  await up(page);
  check('locked, and nothing of her shown', await page.getByText('Enter your PIN').count() === 1 && await page.getByText('Anju').count() === 0);
  const type = async (label, text) => {
    await page.getByRole('textbox', { name: label }).click();
    await page.waitForTimeout(400);
    await page.keyboard.type(text, { delay: 20 });
  };
  await type('6-digit PIN', '000000');
  await page.getByText('That PIN is not right.').first().waitFor({ timeout: 30_000 });
  check('a wrong PIN is refused', true);
  await page.screenshot({ path: '/tmp/lc-lock.png' });
  await type('6-digit PIN', '271828');
  await page.getByRole('button', { name: /Anju/ }).waitFor({ timeout: 30_000 });
  check('the PIN opens it, on the page that was asked for', new URL(page.url()).pathname === '/calendar');

  // The old app's recovery code, and a new PIN set here that the old app then accepts.
  await page.reload();
  await up(page);
  await page.getByRole('button', { name: 'Forgot PIN' }).click();
  await type('Recovery code', code);
  await type('New 6-digit PIN', '314159');
  await type('New PIN again', '314159');
  await page.getByRole('button', { name: 'Next' }).click();

  await page.getByRole('textbox', { name: 'Type the last 4 characters of the code' }).waitFor();
  await page.waitForTimeout(300);
  const next = await page.locator('[flt-semantics-identifier="recovery-code"]').evaluate((x) => (x.getAttribute('aria-label') ?? x.innerText).trim());
  check('a new recovery code is shown', !!next && next !== code);
  await type('Type the last 4 characters of the code', next.slice(-4));
  await page.getByRole('button', { name: 'I have written it down' }).click();
  await page.getByRole('button', { name: /Anju/ }).waitFor({ timeout: 30_000 });
  check('the recovery code opens it', true);

  use(oldBuild);
  await page.goto(site);
  await page.getByLabel('6-digit PIN').fill('314159');
  await page.getByRole('heading', { level: 1 }).getByText('Next period around').waitFor({ timeout: 30_000 });
  check('the Next.js build opens what this one wrote', true);
  check('no errors, no outside requests', page.problems.length === 0, page.problems);
});
