/* Puts the invented data straight into the database, as the app itself would store it. */
import { site } from './common.mjs';
import { seed } from './seed.mjs';

/** `patch(data)` may change the seed, for example the profile's stage. */
export async function loadSeed(page, prefs = {}, patch = (d) => d) {
  const { prefs: base, ...data } = patch(JSON.parse(seed()).data);
  await page.goto(`${site}/icons/icon.svg`);
  await page.evaluate(async ([all, p]) => {
    const db = await new Promise((ok, no) => {
      const r = indexedDB.open('thinkal', 10);
      r.onupgradeneeded = () => {
        r.result.createObjectStore('meta', { keyPath: 'key' });
        r.result.createObjectStore('records', { keyPath: 'id' });
      };
      r.onsuccess = () => ok(r.result);
      r.onerror = () => no(r.error);
    });
    await new Promise((ok, no) => {
      const tx = db.transaction(['meta', 'records'], 'readwrite');
      for (const [kind, rows] of Object.entries(all)) for (const value of rows) tx.objectStore('records').put({ id: value.id, payload: { p: { kind, value } } });
      for (const [key, value] of [['prefs', p], ['schemaVersion', 1], ['rev', 'seed']]) tx.objectStore('meta').put({ key, value });
      tx.oncomplete = ok;
      tx.onerror = () => no(tx.error);
    });
    db.close();
    localStorage.setItem('thinkal.ui', JSON.stringify({ theme: p.theme, lang: p.lang, discreet: p.discreet }));
  }, [data, { ...base, ...prefs }]);
}
