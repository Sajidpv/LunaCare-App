'use client';

/*
 * One language at a time is downloaded, in groups: 'core' (shell and Today), 'pages', 'extra',
 * 'preg' (pregnancy screens), 'weeks' (week texts), 'ux' (check-in, outlook and health notes), 'guide' (Learn), 'contra' (methods and sex notes), 'prod' (what she uses), 'cup' (the guide), 'sym' (later symptom names), 'mode' (perimenopause, pill pack, body notes), 'lock' (PIN and recovery code), 'chart' (ring, estimates, insights) and 'care' (visits, contacts, medicines). A screen says which groups it needs with <Strings>.
 */
import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import type { en } from './en';
import type { enExtra } from './en-extra';
import type { enPages } from './en-pages';
import type { enCare } from './en-care';
import type { enUx } from './en-ux';
import type { enChart } from './en-chart';
import type { enProd } from './en-prod';
import type { enCup } from './en-cup';
import type { enSym } from './en-sym';
import type { enMode } from './en-mode';
import type { enLock } from './en-lock';
import type { enPgPages } from './en-pgpages';
import type { enGuide } from './en-guide';
import type { enPreg } from './en-preg';
import type { enWeeks } from './en-weeks';
import type { enContra } from './en-contra';

export type Lang = 'en' | 'ml';
export type Group = 'core' | 'pages' | 'extra' | 'preg' | 'weeks' | 'care' | 'ux' | 'guide' | 'chart' | 'prod' | 'cup' | 'sym' | 'mode' | 'lock' | 'pgpages' | 'contra';
export type Key =
  | keyof typeof en | keyof typeof enPages | keyof typeof enExtra
  | keyof typeof enPreg | keyof typeof enWeeks | keyof typeof enCare | keyof typeof enUx | keyof typeof enGuide | keyof typeof enChart
  | keyof typeof enProd | keyof typeof enCup | keyof typeof enSym | keyof typeof enMode | keyof typeof enLock | keyof typeof enPgPages | keyof typeof enContra;
export type Params = Record<string, string | number>;

const loaders: Record<Lang, Record<Group, () => Promise<Record<string, string>>>> = {
  en: {
    core: () => import('./en').then((m) => m.en),
    pages: () => import('./en-pages').then((m) => m.enPages),
    extra: () => import('./en-extra').then((m) => m.enExtra),
    preg: () => import('./en-preg').then((m) => m.enPreg),
    weeks: () => import('./en-weeks').then((m) => m.enWeeks),
    care: () => import('./en-care').then((m) => m.enCare),
    ux: () => import('./en-ux').then((m) => m.enUx),
    guide: () => import('./en-guide').then((m) => m.enGuide),
    chart: () => import('./en-chart').then((m) => m.enChart),
    prod: () => import('./en-prod').then((m) => m.enProd),
    cup: () => import('./en-cup').then((m) => m.enCup),
    sym: () => import('./en-sym').then((m) => m.enSym),
    mode: () => import('./en-mode').then((m) => m.enMode),
    lock: () => import('./en-lock').then((m) => m.enLock),
    pgpages: () => import('./en-pgpages').then((m) => m.enPgPages),
    contra: () => import('./en-contra').then((m) => m.enContra),
  },
  ml: {
    core: () => import('./ml').then((m) => m.ml),
    pages: () => import('./ml-pages').then((m) => m.mlPages),
    extra: () => import('./ml-extra').then((m) => m.mlExtra),
    preg: () => import('./ml-preg').then((m) => m.mlPreg),
    weeks: () => import('./ml-weeks').then((m) => m.mlWeeks),
    care: () => import('./ml-care').then((m) => m.mlCare),
    ux: () => import('./ml-ux').then((m) => m.mlUx),
    guide: () => import('./ml-guide').then((m) => m.mlGuide),
    chart: () => import('./ml-chart').then((m) => m.mlChart),
    prod: () => import('./ml-prod').then((m) => m.mlProd),
    cup: () => import('./ml-cup').then((m) => m.mlCup),
    sym: () => import('./ml-sym').then((m) => m.mlSym),
    mode: () => import('./ml-mode').then((m) => m.mlMode),
    lock: () => import('./ml-lock').then((m) => m.mlLock),
    pgpages: () => import('./ml-pgpages').then((m) => m.mlPgPages),
    contra: () => import('./ml-contra').then((m) => m.mlContra),
  },
};

const dictionaries: Record<Lang, Record<string, string>> = { en: {}, ml: {} };
const loaded = new Set<string>();
/** Groups any screen has asked for, so a language change brings them all. */
const requested = new Set<Group>(['core']);

export const isLoaded = (lang: Lang, groups: readonly Group[]) =>
  groups.every((g) => loaded.has(`${lang}:${g}`));

export async function loadStrings(lang: Lang, groups: readonly Group[]): Promise<void> {
  await Promise.all(
    groups.map(async (group) => {
      requested.add(group);
      if (loaded.has(`${lang}:${group}`)) return;
      Object.assign(dictionaries[lang], await loaders[lang][group]());
      loaded.add(`${lang}:${group}`);
    }),
  );
}

export function translate(lang: Lang, key: Key, params: Params = {}, discreet = false): string {
  const dictionary = dictionaries[lang];
  const source = (discreet && dictionary[`discreet.${key}`]) || dictionary[key] || '';
  return source.replace(/\{(\w+)\}/g, (match, name: string) =>
    Object.hasOwn(params, name) ? String(params[name]) : match,
  );
}

type T = (key: Key, params?: Params) => string;

const Context = createContext<{ lang: Lang; t: T }>({
  lang: 'en',
  t: (key, params) => translate('en', key, params),
});

export function I18nProvider(props: { lang: Lang; discreet: boolean; children: ReactNode }) {
  const { lang, discreet } = props;
  const value = useMemo(
    () => ({ lang, t: ((key, params) => translate(lang, key, params, discreet)) as T }),
    [lang, discreet],
  );
  return <Context.Provider value={value}>{props.children}</Context.Provider>;
}

export const useI18n = () => useContext(Context);

/** The language to show: the old one stays until the new one has arrived. */
export function useShownLang(lang: Lang | null): Lang | null {
  const [shown, setShown] = useState<Lang | null>(null);
  useEffect(() => {
    if (!lang) return;
    let live = true;
    void loadStrings(lang, [...requested])
      .then(() => live && setShown(lang))
      .catch(() => undefined);
    return () => {
      live = false;
    };
  }, [lang]);
  return shown;
}

/** True once the groups are there for `lang`. */
export function useLoaded(lang: Lang, groups: readonly Group[]): boolean {
  const [, setCount] = useState(0);
  const ready = isLoaded(lang, groups);
  const wanted = groups.join();
  useEffect(() => {
    let live = true;
    void loadStrings(lang, wanted.split(',') as Group[])
      .then(() => live && setCount((n) => n + 1))
      // A failed download is retried on the next render of the screen.
      .catch(() => undefined);
    return () => {
      live = false;
    };
  }, [lang, wanted]);
  return ready;
}

export function Strings({ need, children }: { need: Group[]; children: ReactNode }) {
  const { lang } = useI18n();
  return useLoaded(lang, need) ? <>{children}</> : null;
}
