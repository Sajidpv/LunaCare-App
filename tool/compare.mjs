/*
 * Every screen of this build beside the same screen of the web app, from the same data.
 *   node tool/compare.mjs [out folder] [--width=360] [--only=light-en,dark-ml] [--screens=today,kit]
 * Needs tool/build_web.sh first, the Next.js build in the web app's out/, and Python with PIL.
 */
import { execFileSync } from 'node:child_process';
import { mkdir, writeFile } from 'node:fs/promises';
import { NOW, oldBuild, built, run, site, up } from './e2e/common.mjs';
import { loadSeed } from './e2e/load_seed.mjs';

const args = process.argv.slice(2);
const opt = (name) => args.find((a) => a.startsWith(`--${name}=`))?.split('=')[1];
const out = args.find((a) => !a.startsWith('--')) ?? '/tmp/lc-compare';
const width = Number(opt('width') ?? 360);
const height = Number(opt('height') ?? (width < 900 ? 1600 : 1000));
const variants = (opt('only') ?? 'light-en,dark-en,light-ml,dark-ml').split(',').map((v) => v.split('-'));

const profile = (d, more) => Object.assign(d.profiles[0], more);
const pregnant = (d) => {
  profile(d, { stage: 'pregnant', showFertile: false, pregnancy: { basis: 'lmp', date: '2026-05-26', startedOn: '2026-12-01' } });
  d.periods = [];
  return d;
};
const first = (d) => {
  profile(d, { stage: 'firstPeriods', birthYear: 2015, birthMonth: 3, showFertile: false, puberty: { discharge: '2026-10', breast: '2025-02' }, bodySigns: undefined });
  d.periods = [];
  return d;
};

const screens = [
  ['today', '/'], ['calendar', '/calendar'], ['cycles', '/cycles'], ['kit', '/kit'], ['settings', '/settings'],
  ...['profile', 'cycle', 'display', 'privacy', 'reminders', 'backup', 'install', 'erase'].map((v) => [`set-${v}`, `/settings#${v}`]),
  ['about', '/about'], ['learn', '/learn'], ['cup', '/cup'], ['doctor', '/doctor'], ['food', '/food'], ['movement', '/movement'],
  ['signs', '/signs'], ['contacts', '/contacts'], ['method', '/method'], ['daily', '/daily'], ['daily-edit', '/daily?view=edit'], ['visits', '/visits'],
  ['welcome', '/welcome', 'none'], ['notfound', '/nothing-here'], ['refused', '/403'], ['weeks-closed', '/weeks'],
  ['preg-today', '/', pregnant], ...['', '/checks', '/food', '/labour', '/moves', '/timer'].map((p) => [`weeks${p.replace('/', '-')}`, `/weeks${p}`, pregnant]),
  ['first-today', '/', first],
].filter(([name]) => !opt('screens') || opt('screens').split(',').includes(name));

/* The web app's addresses of pages end in a slash. */
const oldPath = (path) => path.replace(/^([^?#]*?)\/?($|[?#])/, '$1/$2');

await run(async ({ page: open, use }) => {
  await mkdir(out, { recursive: true });
  for (const [theme, lang] of variants) {
    for (const [build, dir] of [['new', built], ['old', oldBuild]]) {
      use(dir);
      for (const [name, path, data] of screens) {
        const page = await open({ viewport: { width, height }, reducedMotion: 'reduce', colorScheme: theme });
        await page.clock.setFixedTime(new Date(NOW));
        if (data !== 'none') await loadSeed(page, { lang, theme }, data);
        await page.goto(site + (build === 'old' ? oldPath(path) : path));
        try {
          if (build === 'new') await up(page);
          else await page.getByRole('heading', { level: 1 }).first().waitFor({ timeout: 8000 });
          await page.evaluate(() => document.fonts.ready);
          await page.waitForTimeout(build === 'new' ? 900 : 400);
        } catch (e) {
          console.log(`${name} ${theme} ${lang} ${build}: ${e.message.split('\n')[0]}`);
        }
        await page.screenshot({ path: `${out}/${name}-${theme}-${lang}-${build}.png` });
        await page.context().close();
      }
    }
    console.log(`${theme} ${lang} taken`);
  }
  // Sheets of a few pairs each, to look at: this build on the left of each pair.
  const sheets = `
import sys, json
from PIL import Image, ImageDraw
out, names, variants, per, scale = sys.argv[1], json.loads(sys.argv[2]), json.loads(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5])
for theme, lang in variants:
    for n in range(0, len(names), per):
        pairs = []
        for name in names[n:n + per]:
            a, b = (Image.open(f'{out}/{name}-{theme}-{lang}-{k}.png').convert('RGB') for k in ('new', 'old'))
            w, h = int(a.width * scale), int(a.height * scale)
            pair = Image.new('RGB', (2 * w + 4, h + 16), (0, 160, 0))
            pair.paste(a.resize((w, h), Image.LANCZOS), (0, 16))
            pair.paste(b.resize((w, h), Image.LANCZOS), (w + 4, 16))
            ImageDraw.Draw(pair).text((4, 2), f'{name}: new | old', fill=(255, 255, 255))
            pairs.append(pair)
        sheet = Image.new('RGB', (sum(p.width for p in pairs) + 12 * (len(pairs) - 1), pairs[0].height), (255, 140, 0))
        x = 0
        for p in pairs:
            sheet.paste(p, (x, 0))
            x += p.width + 12
        sheet.save(f'{out}/sheet-{width}-{theme}-{lang}-{n // per:02}.png')
`.replace('{width}-', `${width}-`);
  await writeFile(`${out}/sheets.py`, sheets);
  execFileSync('python3', [`${out}/sheets.py`, out, JSON.stringify(screens.map((s) => s[0])), JSON.stringify(variants), width < 900 ? '3' : '1', width < 900 ? '0.62' : '0.6']);
});
