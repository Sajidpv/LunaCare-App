'use client';

import { CalendarDays, ChevronDown, CircleDot, Package, Plus, Rows3, Settings, type LucideIcon } from 'lucide-react';
import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import {
  createContext, Fragment, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode,
} from 'react';
import { I18nProvider, Strings, useI18n, useShownLang, type Key } from '@/i18n';
import { engine } from '@/lib/cycle/hook';
import { defaultItems, invert } from '@/lib/daily';
import { msUntilLocalMidnight, todayLocal } from '@/lib/dates';
import { newId } from '@/lib/id';
import { noteEntry } from '@/lib/nav';
import { lockHeld, releaseLock } from '@/lib/device';
import { SECTION_BG, sectionFor, type Section } from '@/lib/section';
import { HIDE_SEEN_KEY, type Op } from '@/lib/store';
import type { AppData, ISODate, Prefs, Profile } from '@/lib/types';
import { getStore, useStore } from '@/lib/useStore';
import css from './app.module.css';
import { HideCover } from './HideCover';
import { LockScreen, ProfileSheet, QuickSheet } from './lazy';
import { ServiceWorkerUpdate } from './ServiceWorker';
import { Button, buttonClass, cx, Sheet } from './ui';

export interface ToastAction {
  label: string;
  run: () => void;
}

interface App {
  data: AppData;
  prefs: Prefs;
  profile: Profile;
  today: ISODate;
  toast: (text: string, actions?: ToastAction[]) => void;
  /** Saves a batch and shows a toast with Undo. */
  run: (ops: Op[], message: string, more?: ToastAction[]) => void;
  /** Covers the screen, as the Hide button does. */
  hide: () => void;
  /** Unsaved settings forms, in memory only: gone on lock or reload. */
  drafts: Map<string, unknown>;
}

const Context = createContext<App | null>(null);

export function useApp(): App {
  const app = useContext(Context);
  if (!app) throw new Error('useApp outside the shell');
  return app;
}

/** Recomputed on focus and at local midnight. */
function useToday(): ISODate {
  const [today, setToday] = useState(() => todayLocal());
  useEffect(() => {
    let timer: number;
    const update = () => {
      setToday(todayLocal());
      window.clearTimeout(timer);
      timer = window.setTimeout(update, msUntilLocalMidnight() + 500);
    };
    update();
    window.addEventListener('focus', update);
    document.addEventListener('visibilitychange', update);
    return () => {
      window.clearTimeout(timer);
      window.removeEventListener('focus', update);
      document.removeEventListener('visibilitychange', update);
    };
  }, []);
  return today;
}

const TABS: { href: string; label: Key; Icon: LucideIcon }[] = [
  { href: '/', label: 'tab.today', Icon: CircleDot },
  { href: '/calendar/', label: 'tab.calendar', Icon: CalendarDays },
  { href: '/cycles/', label: 'tab.cycles', Icon: Rows3 },
  { href: '/kit/', label: 'tab.kit', Icon: Package },
];

const slash = (path: string) => (path.endsWith('/') ? path : `${path}/`);

/** Blanks the app-switcher picture (best effort) and locks after time away. */
function useAway(pinEnabled: boolean, minutes: number) {
  useEffect(() => {
    let hiddenAt: number | null = null;
    let timer: number | undefined;
    const lock = () => void getStore().lock();
    const change = () => {
      if (document.visibilityState === 'hidden') {
        document.documentElement.dataset.away = '';
        if (!pinEnabled || lockHeld()) return;
        hiddenAt = Date.now();
        if (minutes === 0) lock();
        else timer = window.setTimeout(lock, minutes * 60_000);
      } else {
        delete document.documentElement.dataset.away;
        window.clearTimeout(timer);
        // Timers may not run in the background, so the time away is checked again here.
        if (hiddenAt !== null && Date.now() - hiddenAt >= minutes * 60_000) lock();
        hiddenAt = null;
        releaseLock();
      }
    };
    document.addEventListener('visibilitychange', change);
    return () => {
      window.clearTimeout(timer);
      document.removeEventListener('visibilitychange', change);
    };
  }, [pinEnabled, minutes]);
}

function useSectionColours(section: Section | null, theme: Prefs['theme'] | null) {
  useEffect(() => {
    if (theme === null) return;
    const root = document.documentElement;
    if (section) root.dataset.section = section;
    else delete root.dataset.section;
    if (!section) return;
    // Own tags, placed first so the browser uses them; Next's own may be rendered again.
    const metas = (theme === 'system' ? (['light', 'dark'] as const) : [theme]).map((scheme) => {
      const meta = document.createElement('meta');
      meta.name = 'theme-color';
      meta.content = SECTION_BG[section][scheme];
      if (theme === 'system') meta.media = `(prefers-color-scheme: ${scheme})`;
      return meta;
    });
    document.head.prepend(...metas);
    return () => metas.forEach((meta) => meta.remove());
  }, [section, theme]);
}

export function AppShell({ children }: { children: ReactNode }) {
  const { status, prefs, error, saveError, pinEnabled } = useStore();
  const lang = useShownLang(status === 'loading' ? null : prefs.lang);
  const [covered, setCovered] = useState(false);
  const [explain, setExplain] = useState(false);
  useAway(pinEnabled, prefs.autoLockMin);
  const path = slash(usePathname());
  const { data } = useStore();
  // Estimates for someone with a method record wait for the method engine.
  const [, setEngine] = useState(false);
  const waiting = !engine.m && data.profiles.some((p) => p.contra);
  useEffect(() => {
    if (waiting) void import('@/lib/cycle/method').then(() => setEngine(true));
  }, [waiting]);
  // Locked, loading and hidden screens have no section, so they give nothing away.
  const active = data.profiles.find((p) => p.id === prefs.activeProfileId) ?? data.profiles[0];
  const section = status === 'ready' && !covered ? sectionFor(active, path, prefs.discreet) : null;
  useSectionColours(section, status === 'loading' ? null : prefs.theme);

  useEffect(() => {
    if (status === 'loading') return;
    const root = document.documentElement;
    root.lang = prefs.lang;
    if (prefs.theme === 'system') delete root.dataset.theme;
    else root.dataset.theme = prefs.theme;
    if (prefs.discreet) root.dataset.discreet = '';
    else delete root.dataset.discreet;
  }, [status, prefs]);

  // Esc twice hides, as the header button does.
  useEffect(() => {
    let last = 0;
    const key = (e: KeyboardEvent) => {
      if (e.key !== 'Escape' || e.repeat) return;
      if (Date.now() - last < 700) setCovered(true);
      last = Date.now();
    };
    window.addEventListener('keydown', key, true);
    return () => window.removeEventListener('keydown', key, true);
  }, []);

  const uncover = async () => {
    if (pinEnabled) await getStore().lock();
    setCovered(false);
    try {
      if (!localStorage.getItem(HIDE_SEEN_KEY)) {
        localStorage.setItem(HIDE_SEEN_KEY, '1');
        setExplain(true);
      }
    } catch {
      // Storage can be blocked; she only misses the explanation.
    }
  };

  return (
    <I18nProvider lang={lang ?? prefs.lang} discreet={prefs.discreet}>
      {!lang || status === 'loading' || (status === 'ready' && waiting) ? (
        <main className={css.blocking} aria-busy="true" />
      ) : (
        <>
          {saveError && <SaveError />}
          {status === 'ready' ? (
            <Ready onHide={() => setCovered(true)}>{children}</Ready>
          ) : status === 'locked' ? (
            <LockScreen />
          ) : (
            <Blocked message={error === 'newer' ? 'error.newer' : 'error.unavailable'} />
          )}
          <ServiceWorkerUpdate />
          {explain && status === 'ready' && <Explain onClose={() => setExplain(false)} />}
        </>
      )}
      {covered && lang && <HideCover weekStart={prefs.weekStart} onReturn={() => void uncover()} />}
    </I18nProvider>
  );
}

function Explain({ onClose }: { onClose: () => void }) {
  const { t } = useI18n();
  return (
    <Sheet title={t('hide.explainTitle')} onClose={onClose}>
      <p>{t('hide.explain')}</p>
      <Button variant="primary" onClick={onClose}>{t('hide.ok')}</Button>
    </Sheet>
  );
}

function SaveError() {
  const { t } = useI18n();
  return <p className={css.banner} role="alert">{t('save.failed')}</p>;
}

function Blocked({ message }: { message: Key }) {
  const { t } = useI18n();
  return (
    <main className={css.blocking}>
      <h1 className="title">{t('app.name')}</h1>
      <p role="alert">{t(message)}</p>
    </main>
  );
}

function Ready({ children, onHide }: { children: ReactNode; onHide: () => void }) {
  const { data, prefs } = useStore();
  const { t } = useI18n();
  const today = useToday();
  const path = slash(usePathname());
  const router = useRouter();
  const welcome = path === '/welcome/';
  const profile = data.profiles.find((p) => p.id === prefs.activeProfileId) ?? data.profiles[0];
  const onboarded = prefs.onboarded && !!profile;

  useEffect(() => {
    if (!onboarded && !welcome) router.replace('/welcome/');
    else if (onboarded && welcome) router.replace('/');
  }, [onboarded, welcome, router]);

  // Every profile has the built-in list items, including ones restored from an older backup.
  useEffect(() => {
    if (!onboarded) return;
    const have = new Set(data.routines.map((r) => r.profileId));
    const ops: Op[] = data.profiles
      .filter((p) => !have.has(p.id))
      .flatMap((p) => defaultItems(p.id, newId))
      .map((value) => ({ put: { kind: 'routines', value } }));
    if (ops.length) void getStore().commit(ops);
  }, [onboarded, data.profiles, data.routines]);

  const [note, setNote] = useState<{ text: string; actions: ToastAction[]; key: number } | null>(null);
  const [switching, setSwitching] = useState(false);
  const [logging, setLogging] = useState(false);
  const timer = useRef<number>(undefined);

  const toast = useCallback((text: string, actions: ToastAction[] = []) => {
    window.clearTimeout(timer.current);
    setNote({ text, actions, key: Date.now() });
    timer.current = window.setTimeout(() => setNote(null), 8000);
  }, []);
  useEffect(() => () => window.clearTimeout(timer.current), []);

  const run = useCallback(
    (ops: Op[], message: string, more: ToastAction[] = []) => {
      if (!ops.length) return;
      const undo = invert(getStore().getSnapshot().data, ops);
      // "Saved" is only said once it is on the phone, so a reload after it loses nothing.
      void getStore().commit(ops).then((saved) => {
        if (saved) toast(message, [{ label: t('action.undo'), run: () => void getStore().commit(undo) }, ...more]);
      });
    },
    [toast, t],
  );

  const [drafts] = useState(() => new Map<string, unknown>());
  useEffect(() => noteEntry(), [path]);
  const tabbed = TABS.some((tab) => tab.href === path);

  const app = useMemo(
    () => ({ data, prefs, profile: profile!, today, toast, run, hide: onHide, drafts }),
    [data, prefs, profile, today, toast, run, onHide, drafts],
  );

  const toastView = note && (
    <div className={css.toast} role="status" key={note.key} data-noprint>
      <span>{note.text}</span>
      {note.actions.map((a) => (
        <Button
          key={a.label}
          variant="plain"
          onClick={() => {
            setNote(null);
            a.run();
          }}
        >
          {a.label}
        </Button>
      ))}
    </div>
  );

  if (welcome) return onboarded ? null : <main className={css.main}>{children}</main>;
  if (!onboarded) return null;

  return (
    <Context.Provider value={app}>
      <div className={cx(css.shell, path === '/' && !prefs.discreet && css.wash)}>
        {/* Other pages have their own bar, with Back. */}
        {tabbed && <header className={css.header} data-noprint>
          <Button
            variant="plain"
            className={css.profileButton}
            aria-label={t('profile.current', { name: profile!.name })}
            onClick={() => setSwitching(true)}
          >
            {profile!.name}
            <ChevronDown size={22} strokeWidth={1.75} aria-hidden />
          </Button>
          <div className={css.headerEnd}>
            <Button variant="plain" onClick={onHide}>{t('hide.button')}</Button>
            <Link href="/settings/" className={buttonClass('icon')} aria-label={t('settings.title')}>
              <Settings size={22} strokeWidth={1.75} aria-hidden />
            </Link>
          </div>
        </header>}
        <main className={css.main}>
          {/* A new profile starts with fresh screen state. */}
          <div key={profile!.id}>{children}</div>
        </main>
        <nav className={css.nav} aria-label={t('nav.label')} data-noprint>
          {TABS.map(({ href, label, Icon }, i) => (
            <Fragment key={href}>
              {i === 2 && (
                <button type="button" className={cx(css.tab, css.logTab)} onClick={() => setLogging(true)}>
                  <span className={css.plus}><Plus size={28} strokeWidth={2} aria-hidden /></span>
                  {t('nav.log')}
                </button>
              )}
              <Link href={href} className={css.tab} aria-current={path === href ? 'page' : undefined}>
                <Icon size={22} strokeWidth={1.75} aria-hidden />
                {t(label)}
              </Link>
            </Fragment>
          ))}
        </nav>
        {toastView}
        {switching && <ProfileSheet onClose={() => setSwitching(false)} />}
        {logging && <Strings need={['ux']}><QuickSheet onClose={() => setLogging(false)} /></Strings>}
      </div>
    </Context.Provider>
  );
}
