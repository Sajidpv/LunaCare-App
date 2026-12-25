import { expect, type Page } from './flutter';

/** Collects page errors, console errors and any request to another origin. */
export function watch(page: Page) {
  const problems: string[] = [];
  page.on('pageerror', (e) => problems.push(`${e.message} on ${page.url()} ${e.stack}`));
  if (process.env.E2E_LOG) page.on('console', (m) => console.log('CONSOLE', m.type(), m.text()));
  page.on('console', (m) => m.type() === 'error' && !/status of 404/.test(m.text()) && problems.push(m.text()));
  page.on('requestfailed', (r) => problems.push(`failed ${r.url()} on ${page.url()}`));
  page.on('response', (r) => r.status() >= 400 && problems.push(`${r.status()} ${r.url()}`));
  page.on('request', (r) => {
    const url = new URL(r.url());
    if (url.protocol.startsWith('http') && !url.host.startsWith('127.0.0.1:')) problems.push(`external ${url.host}`);
  });
  return problems;
}

/** The mandatory welcome step: name, birth month and year. */
export async function aboutHer(page: Page, name: string, year = '1998') {
  await page.getByLabel('Name or nickname').fill(name);
  await page.getByLabel('Birth month').selectOption('5');
  await page.getByLabel('Birth year').selectOption(year);
  await page.getByRole('button', { name: 'Continue' }).click();
}

/** From the dates step, past the optional questions and the PIN. */
export async function finishWelcome(page: Page) {
  await page.getByRole('button', { name: 'Continue' }).click();
  await page.getByRole('button', { name: 'Continue' }).click();
  await page.getByRole('button', { name: 'Start using LunaCare' }).click();
}

export async function onboard(page: Page, lastStart: string, lastEnd: string) {
  await page.goto('/');
  await page.getByRole('button', { name: 'English' }).click();
  await page.getByRole('button', { name: 'Continue' }).click();
  await aboutHer(page, 'Anju');
  await page.getByLabel('First day').fill(lastStart);
  await page.getByLabel('Last day, if it has ended').fill(lastEnd);
  await finishWelcome(page);
  await expect(page.getByRole('heading', { level: 1 })).toContainText('Next period around');
}

export const noSideScroll = async (page: Page) =>
  expect(await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth)).toBeLessThanOrEqual(0);
