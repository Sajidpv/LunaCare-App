import { describe, expect, it } from 'vitest';
import { en as core } from '@/i18n/en';
import { enCare } from '@/i18n/en-care';
import { enExtra } from '@/i18n/en-extra';
import { enPreg } from '@/i18n/en-preg';
import { enWeeks } from '@/i18n/en-weeks';
import { mlCare } from '@/i18n/ml-care';
import { mlPreg } from '@/i18n/ml-preg';
import { mlWeeks } from '@/i18n/ml-weeks';
import { enPages } from '@/i18n/en-pages';
import { ml as mlCore } from '@/i18n/ml';
import { mlExtra } from '@/i18n/ml-extra';
import { mlPages } from '@/i18n/ml-pages';
import { enUx } from '@/i18n/en-ux';
import { enGuide } from '@/i18n/en-guide';
import { mlGuide } from '@/i18n/ml-guide';
import { enChart } from '@/i18n/en-chart';
import { mlChart } from '@/i18n/ml-chart';
import { mlUx } from '@/i18n/ml-ux';
import { enProd } from '@/i18n/en-prod';
import { enCup } from '@/i18n/en-cup';
import { enSym } from '@/i18n/en-sym';
import { enMode } from '@/i18n/en-mode';
import { enLock } from '@/i18n/en-lock';
import { enPgPages } from '@/i18n/en-pgpages';
import { mlProd } from '@/i18n/ml-prod';
import { mlCup } from '@/i18n/ml-cup';
import { mlSym } from '@/i18n/ml-sym';
import { mlMode } from '@/i18n/ml-mode';
import { mlLock } from '@/i18n/ml-lock';
import { mlPgPages } from '@/i18n/ml-pgpages';
import { enContra } from '@/i18n/en-contra';
import { mlContra } from '@/i18n/ml-contra';

const en: Record<string, string> = { ...core, ...enPages, ...enExtra, ...enPreg, ...enWeeks, ...enCare, ...enUx, ...enGuide, ...enChart, ...enProd, ...enCup, ...enSym, ...enMode, ...enLock, ...enPgPages, ...enContra };
const ml: Record<string, string> = { ...mlCore, ...mlPages, ...mlExtra, ...mlPreg, ...mlWeeks, ...mlCare, ...mlUx, ...mlGuide, ...mlChart, ...mlProd, ...mlCup, ...mlSym, ...mlMode, ...mlLock, ...mlPgPages, ...mlContra };
const holes = (s: string) => (s.match(/\{\w+\}/g) ?? []).sort().join();
const keys = Object.keys(en);

/* Safety and medical wording stays plain even in discreet mode. */
// family.* is hidden in discreet mode or names no period.
const KEEPS_PLAIN = /^(family\.|preg\.|first\.|flag\.|about\.|doc\.|food\.|move\.|signs\.|privacy\.|flow\.|log\.soaking|pg\.|wk\.|care\.|med\.forText|cup\.|peri\.|body\.|symptom\.alias\.|stage\.|fertile\.caution|share\.text$|kit\.period|set\.(typicalPeriod|hormonal)|install\.|contra\.|ec\.|sex\.|effect\.|rule\.|chance\.no\.|log\.askBleed|about\.worried)/;
const PERIOD_WORDS = /period|\bflow\b|bleeding|പീരിയഡ്|ആർത്തവ|രക്തസ്രാവ|ഫ്ലോ/i;

describe('i18n', () => {
  it('has the same keys in both languages, none in two groups', () => {
    expect(Object.keys(ml).sort()).toEqual([...keys].sort());
    const groups = [core, enPages, enExtra, enPreg, enWeeks, enCare, enUx, enGuide, enChart, enProd, enCup, enSym, enMode, enLock, enPgPages, enContra].reduce((n, d) => n + Object.keys(d).length, 0);
    expect(keys.length).toBe(groups);
  });

  it('has no empty strings and the same placeholders in en and ml', () => {
    for (const key of keys) {
      expect(en[key].trim(), key).not.toBe('');
      expect(ml[key].trim(), key).not.toBe('');
      expect(holes(ml[key]), key).toBe(holes(en[key]));
    }
  });

  // SPEC §10 test 16.
  it('keeps period, flow and bleeding words out of discreet strings', () => {
    for (const dictionary of [en, ml]) {
      for (const [key, value] of Object.entries(dictionary)) {
        // Placeholder names are never shown, so they are not words.
        if (key.startsWith('discreet.')) expect(value.replace(/\{\w+\}/g, ''), key).not.toMatch(PERIOD_WORDS);
      }
    }
  });

  it('has a discreet form for every interface label that names a period', () => {
    const missing = keys.filter(
      (key) =>
        !key.startsWith('discreet.') && !KEEPS_PLAIN.test(key) &&
        (PERIOD_WORDS.test(en[key]) || PERIOD_WORDS.test(ml[key])) && !(`discreet.${key}` in en),
    );
    expect(missing).toEqual([]);
  });

  it('has no diet, weight-loss, cure or streak wording', () => {
    const banned = /calorie|\bbmi\b|weight[- ]loss|lose weight|fasting|supplement|\bcure|streak|missed|കലോറി|ഭാരം കുറ|ഉപവാസം|സപ്ലിമെന്റ്/i;
    for (const key of keys) {
      // "I missed it" answers a pill that was not marked; it counts nothing.
      const text = (s: string) => (key.startsWith('pack.') ? s.replace(/missed/g, '') : s.replace(/missed period/gi, ''));
      expect(text(en[key]), key).not.toMatch(banned);
      expect(ml[key], key).not.toMatch(banned);
      if (key !== 'signs.noBest' && key !== 'pg.saved') expect(en[key], key).not.toMatch(/\bbest\b/i);
    }
  });
});
