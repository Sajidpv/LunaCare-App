/*
 * The web app's end-to-end tests, pointed at the Flutter build. This file teaches Playwright
 * the few places where Flutter's page differs from HTML, so that the tests stay as they were:
 *   - the page is up when the splash is gone and the semantics tree is there;
 *   - a chip or a switch is role=switch (the web app had buttons with aria-pressed);
 *   - a text box takes typing only once it has the focus;
 *   - a date box opens a calendar, and a list box opens a menu;
 *   - a file box exists only while it is asked for.
 */
import { test as base, expect, type Locator, type Page } from '@playwright/test';
import en from '../../../assets/i18n/en.json';

export { expect };
export type { Locator, Page };

export const up = (page: Page) =>
  page.waitForFunction(() => !document.getElementById('splash') && !!document.querySelector('flt-semantics'), null, { timeout: 60_000 });

const words = en as unknown as Record<string, string>;
const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

const patched = new WeakSet<object>();
type Proto = Record<string, (...args: any[]) => any>;

/** `button` finds chips and switches too. */
function patchRoles(proto: Proto) {
  if (patched.has(proto)) return;
  patched.add(proto);
  const byRole = proto.getByRole;
  const byLabel = proto.getByLabel;
  // A date or list box is a button that says "Label, value".
  proto.getByLabel = function (this: unknown, label: string | RegExp, options?: object) {
    const found = byLabel.call(this, label, options) as Locator;
    const exact = (options as { exact?: boolean } | undefined)?.exact;
    const name = typeof label === 'string' ? new RegExp(`^${label.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}${exact ? '' : '[^,]*'}, `) : label;
    return found.or(byRole.call(this, 'button', { name }) as Locator);
  };
  proto.getByRole = function (this: unknown, role: string, options?: object) {
    const found = byRole.call(this, role, options) as Locator;
    return role === 'button' ? found.or(byRole.call(this, 'switch', options) as Locator) : found;
  };
}

async function pickDate(box: Locator, iso: string) {
  const page = box.page();
  await box.click();
  await page.getByRole('button', { name: /Switch to input|ഇൻപുട്ടിലേക്ക് മാറുക/ }).click();
  const input = page.getByRole('dialog').last().getByRole('textbox');
  const [y, m, d] = iso.split('-');
  await typeInto(input, `${d}/${m}/${y}`);
  const ok = page.getByRole('button', { name: /^(OK|ശരി)$/ });
  await ok.click();
  await expect(ok).toHaveCount(0);
}

/** Flutter listens to its input only while it has the focus. */
async function typeInto(box: Locator, text: string) {
  const page = box.page();
  // A field that opened with the cursor in it is not clicked: a click in the same moment as it
  // appears, faster than any finger, takes the cursor away again.
  if (!(await box.evaluate((x) => x === document.activeElement))) await box.click();
  await expect(box).toBeFocused();
  await page.waitForTimeout(150);
  await page.keyboard.press('ControlOrMeta+a');
  if (text) await page.keyboard.type(text, { delay: 5 });
  else await page.keyboard.press('Backspace');
  await page.waitForTimeout(100);
}

const choosers = new WeakMap<Page, Promise<import('@playwright/test').FileChooser>>();

function patchLocator(proto: Proto) {
  if (patched.has(proto)) return;
  patchRoles(proto);
  // Flutter redraws with the next frame; `check` would look before that.
  proto.check = async function (this: Locator) {
    await this.waitFor();
    if ((await this.getAttribute('aria-checked')) !== 'true') await this.click();
    await expect(this).toBeChecked();
  };
  const files = proto.setInputFiles;
  proto.setInputFiles = async function (this: Locator, value: unknown) {
    // The box is made and clicked by the app, never put in the page: a button stands where
    // the web app had the box, and the browser's chooser is used.
    choosers.delete(this.page());
    await this.page().locator('flt-semantics-host').getByRole('button', { name: /^(Backup file|ബാക്കപ്പ് ഫയൽ)/ }).click();
    for (let i = 0; i < 100 && !choosers.has(this.page()); i++) await this.page().waitForTimeout(100);
    const chooser = choosers.get(this.page());
    if (!chooser) return files.call(this, value);
    choosers.delete(this.page());
    await (await chooser).setFiles(value as string);
  };
  proto.fill = async function (this: Locator, value: string) {
    // A date box that holds a date has a second button, "Delete, …", with the same words.
    const all = this;
    await all.first().waitFor();
    let box = all.first();
    for (const one of await all.all()) {
      if (!(await one.evaluate((x) => x.getAttribute('role') === 'switch' || (x.textContent || x.getAttribute('aria-label') || '').startsWith('Delete,')))) {
        box = one;
        break;
      }
    }
    if (/^\d{4}-\d\d-\d\d$/.test(value) && !(await box.evaluate((x) => x instanceof HTMLInputElement || x instanceof HTMLTextAreaElement))) return pickDate(box, value);
    return typeInto(box, value);
  };
  proto.selectOption = async function (this: Locator, value: string) {
    const month = /month/i.test(await said(this.first()));
    await this.first().click();
    const name = month ? MONTHS[Number(value) - 1] : (words[`contra.m.${value}`] ?? value);
    await this.page().getByRole('menuitem', { name, exact: true }).click();
    await expect(this.page().getByRole('menuitem')).toHaveCount(0);
  };
}

export const test = base.extend({
  page: async ({ page }, use) => {
    const proto = Object.getPrototypeOf(page) as Proto;
    patchRoles(proto);
    patchLocator(Object.getPrototypeOf(page.locator('html')) as Proto);
    // Words said at once are also held for a moment by Flutter's announcer: only the page is searched.
    page.getByText = (text, options) => page.locator('flt-semantics-host').getByText(text, options);
    page.on('filechooser', (c) => choosers.set(page, Promise.resolve(c)));
    const goto = page.goto.bind(page);
    const reload = page.reload.bind(page);
    page.goto = async (url, options) => {
      const answer = await goto(url, options);
      if (!/\.(svg|json|webmanifest)$/.test(url)) await up(page);
      return answer;
    };
    page.reload = async (options) => {
      const answer = await reload(options);
      await up(page);
      return answer;
    };
    await use(page);
  },
});

/** What a screen reader is given for a node, written in it or on it. */
export const said = async (node: Locator) => {
  await node.waitFor();
  return node.evaluate((x) => (x.textContent || x.getAttribute('aria-label') || '').trim());
};

/** Everything written or said inside a node: text and the labels of nodes. */
export const allText = (node: Locator) =>
  node.evaluate((root) => [root, ...root.querySelectorAll('*')].flatMap((x) => [x.getAttribute('aria-label') ?? '', ...[...x.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent ?? '')]).filter(Boolean).join('\n'));

const GROUNDS: Record<string, string> = {
  '#f5f0ff': 'pcos', '#1c1230': 'pcos', '#fff3ea': 'pregnancy', '#281408': 'pregnancy', '#edf9f8': 'first', '#0b2122': 'first', '#fff0f5': '', '#241019': '',
};
const ground = (page: Page) => page.evaluate(() => document.querySelector<HTMLMetaElement>('meta[name="theme-color"]')!.content.toLowerCase());

/** The colour section in force ('' for none). The web app said it in `<html data-section>`. */
export const section = (page: Page) => expect.poll(async () => GROUNDS[await ground(page)]);
export const theme = (page: Page) => expect.poll(async () => (parseInt((await ground(page)).slice(1, 3), 16) < 128 ? 'dark' : 'light'));
