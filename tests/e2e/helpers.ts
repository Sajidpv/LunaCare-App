import { expect, type Page } from '@playwright/test';

/** Collects page errors, console errors and any request to another origin. */
export function watch(page: Page) {
  const problems: string[] = [];
  page.on('pageerror', (e) => problems.push(e.message));
  page.on('console', (m) => m.type() === 'error' && problems.push(m.text()));
  page.on('request', (r) => {
    const url = new URL(r.url());
    if (url.protocol.startsWith('http') && url.host !== '127.0.0.1:4173') problems.push(`external ${url.host}`);
  });
  return problems;
}

export async function onboard(page: Page, lastStart: string, lastEnd: string) {
  await page.goto('/');
  await page.getByRole('button', { name: 'English' }).click();
  await page.getByRole('button', { name: 'Next' }).click();
  await page.getByLabel('Name or nickname').fill('Anju');
  await page.getByRole('button', { name: 'Next' }).click();
  await page.getByLabel('First day').fill(lastStart);
  await page.getByLabel('Last day, if it has ended').fill(lastEnd);
  await page.getByRole('button', { name: 'Start using LunaCare' }).click();
  await expect(page.getByRole('heading', { level: 1 })).toContainText('Next period around');
}

export const noSideScroll = async (page: Page) =>
  expect(await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth)).toBeLessThanOrEqual(0);
