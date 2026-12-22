/* Text and control colours of every scope, read from the stylesheet itself. */
import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { SECTION_BG } from '@/lib/section';

const css = readFileSync(new URL('../../src/app/globals.css', import.meta.url), 'utf8');

const tokens = (body: string) =>
  Object.fromEntries([...body.matchAll(/--([\w-]+): (#[0-9a-f]{6})/g)].map((m) => [m[1], m[2]]));
const block = (selector: string) => tokens(css.slice(css.indexOf(`${selector} {`)).split('}')[0]);

const luminance = (hex: string) =>
  [1, 3, 5]
    .map((i) => parseInt(hex.slice(i, i + 2), 16) / 255)
    .map((c) => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4))
    .reduce((sum, c, i) => sum + c * [0.2126, 0.7152, 0.0722][i], 0);
const contrast = (a: string, b: string) => {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
};

const base = { light: block(':root'), dark: block(":root[data-theme='dark']") };

describe('section colours', () => {
  for (const section of ['pcos', 'pregnancy', 'first'] as const) {
    for (const theme of ['light', 'dark'] as const) {
      it(`${section} ${theme} keeps contrast and only overrides ground and action colours`, () => {
        const own = block(theme === 'light' ? `:root[data-section='${section}']` : `:root[data-theme='dark'][data-section='${section}']`);
        expect(Object.keys(own).sort()).toEqual(['bg', 'line', 'on-primary', 'primary', 'sunk', 'surface']);
        expect(own.bg).toBe(SECTION_BG[section][theme].toLowerCase());
        const all = { ...base[theme], ...own };
        for (const ground of [all.bg, all.surface, all.sunk]) {
          for (const text of [all.ink, all.muted, all.primary]) expect(contrast(text, ground)).toBeGreaterThanOrEqual(4.5);
          expect(contrast(all.control, ground)).toBeGreaterThanOrEqual(3);
        }
        expect(contrast(all['on-primary'], all.primary)).toBeGreaterThanOrEqual(4.5);
      });
    }
  }
});
