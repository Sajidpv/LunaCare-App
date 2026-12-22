import { expect, type Page } from '@playwright/test';

export const NOW = '2026-12-22T10:40:00+05:30';
export const ROUTES = ['/', '/calendar/', '/cycles/', '/kit/', '/visits/', '/contacts/', '/weeks/', '/settings/', '/doctor/', '/daily/', '/signs/', '/food/', '/movement/', '/about/', '/cup/', '/learn/', '/method/'];

/** A made-up year of cycles, in the app's own backup format. */
export function seed() {
  const id = (n: string) => `seed-${n}`;
  const profileId = id('p');
  const starts = ['2026-07-14', '2026-08-12', '2026-09-09', '2026-10-10', '2026-11-07', '2026-12-05'];
  return JSON.stringify({
    app: 'thinkal', format: 1, schema: 1, exportedAt: '2026-12-20T10:00:00.000Z', encrypted: false,
    data: {
      prefs: { lang: 'en', theme: 'system', discreet: false, weekStart: 0, tempUnit: 'C', autoLockMin: 1, onboarded: true, checkInAuto: false, activeProfileId: profileId },
      profiles: [{ id: profileId, name: 'Anju', createdAt: '2026-07-14T00:00:00.000Z', stage: 'cycling', alwaysUseTypical: false, hormonal: false, showFertile: true, showIntimacy: false, pastPregnancies: [], dismissed: {},
        bodySigns: { enabled: true, adult: true, told: 'skip', track: ['acne'], showWeight: true, showWaist: false, hideFood: false, level: 'beginner' } }],
      periods: starts.map((start, i) => ({ id: id(`d${i}`), profileId, start, end: `${start.slice(0, 8)}${String(Number(start.slice(8)) + 4).padStart(2, '0')}` })),
      logs: [{ id: id('l'), profileId, date: '2026-12-21', symptoms: ['cramps'], moods: ['calm'], pain: 1, note: 'Quiet seed note', doses: [] }],
      items: [{ id: id('k'), profileId, kind: 'medicine', name: 'Iron tablet', times: ['09:00'], when: 'daily', stock: 20 }],
      purchases: [], plans: [{ id: id('t'), profileId, title: 'Temple visit', start: '2027-01-03', end: '2027-01-04', kind: 'plan' }],
      checkins: [], routines: [], ticks: [],
    },
  });
}

/** Onboards by restoring the seed file, which is also the "restore instead" path. */
export async function restoreSeed(page: Page) {
  await page.goto('/');
  await page.getByRole('button', { name: 'English' }).click();
  await page.getByRole('button', { name: 'Restore a backup instead' }).click();
  await page.locator('input[type=file]').setInputFiles({ name: 'seed.json', mimeType: 'application/json', buffer: Buffer.from(seed()) });
  await page.getByRole('button', { name: 'Replace all' }).click();
  await expect(page.getByRole('heading', { level: 1 })).toContainText('Next period around');
}

export async function prefer(page: Page, lang: 'en' | 'ml', theme: 'light' | 'dark') {
  await page.goto('/settings/#display');
  const display = page.locator('#display');
  await display.getByRole('button', { name: lang === 'ml' ? 'മലയാളം' : 'English' }).click();
  await expect(page.locator('html')).toHaveAttribute('lang', lang);
  // The theme chips are the second group: system, light, dark.
  const chips = display.getByRole('group').nth(1).getByRole('button');
  await chips.nth(theme === 'light' ? 1 : 2).click();
  await expect(page.locator('html')).toHaveAttribute('data-theme', theme);
  // Saving follows the screen update; leaving the page at once would cut it off.
  await expect.poll(async () => (await dump(page)).text).toContain(`"theme":"${theme}"`);
}

/** Every record of every IndexedDB store, with binary values read as text. */
export const dump = (page: Page) =>
  page.evaluate(async () => {
    const out: Record<string, unknown[]> = {};
    for (const { name } of await indexedDB.databases()) {
      const db = await new Promise<IDBDatabase>((ok, no) => {
        const r = indexedDB.open(name!);
        r.onsuccess = () => ok(r.result);
        r.onerror = () => no(r.error);
      });
      for (const store of Array.from(db.objectStoreNames)) {
        out[store] = await new Promise((ok) => {
          const r = db.transaction(store).objectStore(store).getAll();
          r.onsuccess = () => ok(r.result);
        });
      }
      db.close();
    }
    const text = JSON.stringify(out, (_k, v) =>
      v instanceof ArrayBuffer || ArrayBuffer.isView(v)
        ? new TextDecoder().decode(v instanceof ArrayBuffer ? v : new Uint8Array(v.buffer, v.byteOffset, v.byteLength))
        : v);
    return { out, text };
  });
