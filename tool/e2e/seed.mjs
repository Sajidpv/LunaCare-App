/* Copied from tests/e2e/seed.ts of the web app: invented data. */
/** A made-up year of cycles, in the app's own backup format. */
export function seed() {
  const id = (n) => `seed-${n}`;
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

