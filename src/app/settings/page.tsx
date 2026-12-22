'use client';

/*
 * A list of sections, each opening its own view (the part of the address after #). Stored
 * values are read as text and changed only through Edit, then Save or Cancel.
 */
import {
  Archive, Bell, BookOpen, HeartPulse, ChevronRight, ClipboardList, Download, Info, Languages, Lock, Phone, Repeat, Trash2, User, Baby,
  type LucideIcon,
} from 'lucide-react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useEffect, useRef, useState, useSyncExternalStore, type ReactNode } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { FamilyFields, withWho, type Who } from '@/components/FamilyFields';
import { DeleteSigns } from '@/components/DeleteSigns';
import { InstallHelp, MakeBackup, ModeSettings, PinAskSheet, SexSettings, SettingsProducts, PinSettings, PregSettings, ProfileSheet, Reminders, RestoreBackup, StopSheet } from '@/components/lazy';
import { OptInSheet } from '@/components/OptIn';
import { STAGES } from '@/components/ProfileSheet';
import { PregnancyDates, pregnancyRange, type Basis } from '@/components/Pregnancy';
import { TopBar } from '@/components/TopBar';
import { Actions, Button, buttonClass, Choice, Confirm, Field, Sheet, Stepper, Switch } from '@/components/ui';
import { Strings, useI18n } from '@/i18n';
import { isMinor } from '@/lib/age';
import { stopPregnancy } from '@/lib/cycle/pregnancy';
import { KINDS } from '@/lib/db';
import { formatDate, todayLocal } from '@/lib/dates';
import { isOtherAdult } from '@/lib/family';
import { canGoBack, pushView } from '@/lib/nav';
import type { Op } from '@/lib/store';
import {  type Profile, type Stage } from '@/lib/types';
import { getStore, useStore } from '@/lib/useStore';
import { LIMITS } from '@/lib/limits';

const save = (profile: Profile) => void getStore().commit([{ put: { kind: 'profiles', value: profile } }]);

const changed = () => window.dispatchEvent(new Event('hashchange'));
const openView = (id: string) => {
  pushView(`/settings/#${id}`);
  changed();
  window.scrollTo(0, 0);
};
function subscribe(listener: () => void) {
  window.addEventListener('hashchange', listener);
  window.addEventListener('popstate', listener);
  return () => {
    window.removeEventListener('hashchange', listener);
    window.removeEventListener('popstate', listener);
  };
}

/**
 * A group that is read until Edit is tapped. An unfinished edit is kept while the app stays
 * open, and leaving it says so, so nothing is lost without a word.
 */
function useEditable<T>(view: string, current: T) {
  const { profile, drafts, toast } = useApp();
  const { t } = useI18n();
  const router = useRouter();
  const key = `${profile.id}:${view}`;
  const [draft, setDraft] = useState<T | undefined>(() => drafts.get(key) as T | undefined);
  const dirty = draft !== undefined && JSON.stringify(draft) !== JSON.stringify(current);
  const root = useRef<HTMLDivElement>(null);
  const edited = useRef(false);

  const set = (next: T | undefined) => {
    if (next === undefined) drafts.delete(key);
    else drafts.set(key, next);
    setDraft(next);
  };

  const editing = draft !== undefined;
  // Focus follows the change between reading and editing.
  useEffect(() => {
    if (!editing && !edited.current) return;
    edited.current = editing;
    root.current?.querySelector<HTMLElement>(editing ? 'input, button' : '[data-edit]')?.focus();
  }, [editing]);

  const left = useRef({ dirty, toast, t, router });
  useEffect(() => {
    left.current = { dirty, toast, t, router };
  });
  useEffect(() => () => {
    const { dirty: unsaved, toast: say, t: word, router: go } = left.current;
    if (!unsaved || !drafts.has(key)) return;
    say(word('set.unsaved'), [{
      label: word('set.resume'),
      run: () => (location.pathname.startsWith('/settings') ? openView(view) : go.push(`/settings/#${view}`)),
    }]);
  }, [drafts, key, view]);
  useEffect(() => {
    if (!dirty) return;
    const warn = (e: BeforeUnloadEvent) => e.preventDefault();
    window.addEventListener('beforeunload', warn);
    return () => window.removeEventListener('beforeunload', warn);
  }, [dirty]);

  return [{ draft, start: () => set(current), set, stop: () => set(undefined) }, root] as const;
}

function Values({ rows }: { rows: [string, ReactNode][] }) {
  return (
    <dl className={css.values}>
      {rows.map(([label, value]) => (
        <div key={label}><dt>{label}</dt><dd>{value}</dd></div>
      ))}
    </dl>
  );
}

function EditActions({ onCancel }: { onCancel: () => void }) {
  const { t } = useI18n();
  return (
    <Actions>
      <Button onClick={onCancel}>{t('action.cancel')}</Button>
      <Button variant="primary" type="submit">{t('action.save')}</Button>
    </Actions>
  );
}

function ProfileView() {
  const { data, profile, today, toast } = useApp();
  const { t, lang } = useI18n();
  const current: Who & { name: string; stage: Stage; basis: Basis; pregDate: string } = {
    name: profile.name, stage: profile.stage, relation: profile.relation,
    birthYear: profile.birthYear, birthMonth: profile.birthMonth, birthDay: profile.birthDay,
    basis: profile.pregnancy?.basis ?? 'lmp', pregDate: profile.pregnancy?.date ?? '',
  };
  const [edit, root] = useEditable('profile', current);
  const { draft } = edit;
  const [error, setError] = useState<string>();
  const [stopped, setStopped] = useState(false);
  const [switching, setSwitching] = useState(false);
  const [deleting, setDeleting] = useState(false);

  const submit = () => {
    if (!draft) return;
    const name = draft.name.trim();
    if (!name) return setError(t('set.nameNeeded'));
    setError(undefined);
    let next: Profile = profile;
    if (draft.stage !== profile.stage) {
      const pregnant = profile.stage === 'pregnant';
      if (pregnant) setStopped(true);
      const base = pregnant && profile.pregnancy ? stopPregnancy(profile, today) : profile;
      next = { ...base, stage: draft.stage, showFertile: draft.stage === 'cycling' && (profile.stage !== 'cycling' || base.showFertile) };
    }
    if (draft.stage === 'pregnant' && draft.pregDate && (draft.pregDate !== current.pregDate || draft.basis !== current.basis)) {
      const { min, max } = pregnancyRange(draft.basis, today);
      if (draft.pregDate < min || draft.pregDate > max) return setError(t('set.badDate'));
      next = { ...next, pregnancy: { basis: draft.basis, date: draft.pregDate, startedOn: profile.pregnancy?.startedOn ?? today } };
    }
    save(withWho({ ...next, name }, { relation: draft.relation, birthYear: draft.birthYear, birthMonth: draft.birthMonth, birthDay: draft.birthDay }));
    edit.stop();
    toast(t('set.saved'));
  };

  const remove = () => {
    const other = data.profiles.find((p) => p.id !== profile.id)!.id;
    // A family event is everyone's, so it moves to someone who stays.
    const family = data.plans.filter((p) => p.family && p.profileId === profile.id);
    const ops: Op[] = KINDS.flatMap((kind) =>
      data[kind]
        .filter((x) => (kind === 'profiles' ? x.id === profile.id : (x as { profileId?: string }).profileId === profile.id))
        .filter((x) => !family.some((p) => p.id === x.id))
        .map((x): Op => ({ remove: { kind, id: x.id } })),
    );
    ops.push(...family.map((p): Op => ({ put: { kind: 'plans', value: { ...p, profileId: other } } })));
    void getStore().setPrefs({ activeProfileId: other });
    void getStore().commit(ops);
    setDeleting(false);
  };

  const two = (n: number) => String(n).padStart(2, '0');
  const birth = profile.birthYear
    ? profile.birthMonth
      ? formatDate(`${profile.birthYear}-${two(profile.birthMonth)}-${two(profile.birthDay ?? 1)}`, lang, {
          ...(profile.birthDay ? { day: 'numeric' as const } : {}), month: 'long', year: 'numeric',
        })
      : String(profile.birthYear)
    : t('set.notSet');

  return (
    <div ref={root} className={css.form}>
      {draft ? (
        <form className={css.form} noValidate onSubmit={(e) => { e.preventDefault(); submit(); }}>
          <Field label={t('set.profileName')} value={draft.name} maxLength={LIMITS.name} error={error}
            onChange={(e) => edit.set({ ...draft, name: e.target.value })} />
          <FamilyFields value={draft} today={today} onChange={(who) => edit.set(withWho(draft, who))} />
          {isOtherAdult(draft, today) && <p className={css.muted}>{t('family.consent')}</p>}
          <Choice label={t('set.stage')} value={draft.stage} onChange={(stage) => stage && edit.set({ ...draft, stage })}
            options={STAGES.map((s) => [s, t(`stage.${s}`)] as const)} />
          {draft.stage === 'pregnant' && (
            <PregnancyDates basis={draft.basis} date={draft.pregDate} today={today}
              onChange={(basis, pregDate) => edit.set({ ...draft, basis, pregDate })} />
          )}
          <EditActions onCancel={() => { setError(undefined); edit.stop(); }} />
        </form>
      ) : (
        <>
          <Values rows={[
            [t('set.name'), profile.name],
            [t('family.relation'), profile.relation ? t(`family.rel.${profile.relation}`) : t('set.notSet')],
            [t('set.birth'), birth],
            [t('set.stage'), t(`stage.${profile.stage}`)],
            ...(profile.stage === 'pregnant' && profile.pregnancy
              ? [[t(profile.pregnancy.basis === 'lmp' ? 'preg.lmp' : 'preg.dueDate'), formatDate(profile.pregnancy.date, lang, { day: 'numeric', month: 'long', year: 'numeric' })] as [string, ReactNode]]
              : []),
          ]} />
          {isOtherAdult(profile, today) && <p className={css.muted}>{t('family.consent')}</p>}
          <Button variant="primary" data-edit onClick={edit.start}>{t('action.edit')}</Button>
          <Button onClick={() => setSwitching(true)}>{t('profile.switch')}</Button>
          {data.profiles.length > 1 && <Button variant="plain" onClick={() => setDeleting(true)}>{t('set.deleteProfile')}</Button>}
        </>
      )}
      {stopped && <StopSheet onClose={() => setStopped(false)} />}
      {switching && <ProfileSheet onClose={() => setSwitching(false)} />}
      {deleting && (
        <Confirm danger title={t('set.deleteProfile')} body={t('set.deleteProfileAsk', { name: profile.name })}
          confirm={t('action.delete')} onConfirm={remove} onClose={() => setDeleting(false)} />
      )}
    </div>
  );
}

interface CycleDraft {
  typicalCycle?: number;
  typicalPeriod?: number;
  alwaysUseTypical: boolean;
  hormonal: boolean;
  showFertile: boolean;
  showIntimacy: boolean;
  showList: boolean;
}

function CycleView() {
  const { profile, today, toast } = useApp();
  const { t } = useI18n();
  const [sheet, setSheet] = useState<'signs' | 'delete' | 'pin' | null>(null);
  const { pinEnabled } = useStore();
  const [errors, setErrors] = useState<{ cycle?: string; period?: string }>({});
  const young = profile.stage === 'firstPeriods' || isMinor(profile, today);
  const pregnant = profile.stage === 'pregnant';
  const current: CycleDraft = {
    typicalCycle: profile.typicalCycle, typicalPeriod: profile.typicalPeriod, alwaysUseTypical: profile.alwaysUseTypical,
    hormonal: profile.hormonal, showFertile: profile.showFertile, showIntimacy: profile.showIntimacy,
    showList: !profile.daily?.hidden,
  };
  const [edit, root] = useEditable('cycle', current);
  const { draft } = edit;

  const submit = () => {
    if (!draft) return;
    const bad: typeof errors = {};
    const within = (n: number | undefined, min: number, max: number) => n === undefined || (n >= min && n <= max);
    if (!within(draft.typicalCycle, 15, 90)) bad.cycle = t('set.cycleRange');
    if (!within(draft.typicalPeriod, 1, 14)) bad.period = t('set.periodRange');
    setErrors(bad);
    if (bad.cycle || bad.period) return;
    const { showList, ...values } = draft;
    const next: Profile = { ...profile, ...values };
    for (const key of ['typicalCycle', 'typicalPeriod'] as const) if (next[key] === undefined) delete next[key];
    if (showList !== current.showList) next.daily = { hidden: !showList, presetOffered: profile.daily?.presetOffered ?? false };
    // Asked once, when sex notes are first turned on without a PIN.
    if (next.showIntimacy && !profile.showIntimacy && !pinEnabled && !profile.dismissed.pinAsk) {
      next.dismissed = { ...next.dismissed, pinAsk: '1' };
      setSheet('pin');
    }
    save(next);
    edit.stop();
    toast(t('set.saved'));
  };

  const yes = (on: boolean) => t(on ? 'action.yes' : 'action.no');
  const days = (n?: number) => (n === undefined ? t('set.notSet') : String(n));
  const toggle = (key: 'alwaysUseTypical' | 'hormonal' | 'showFertile' | 'showIntimacy' | 'showList', label: string, hint?: string) =>
    draft && <Switch label={label} hint={hint} checked={draft[key]} onChange={(on) => edit.set({ ...draft, [key]: on })} />;

  return (
    <div ref={root} className={css.form}>
      {draft ? (
        <form className={css.form} noValidate onSubmit={(e) => { e.preventDefault(); submit(); }}>
          {!pregnant && (
            <>
              <Stepper label={t('set.typicalCycle')} value={draft.typicalCycle} step={1} min={0} max={90} error={errors.cycle}
                onChange={(n) => edit.set({ ...draft, typicalCycle: n })} />
              <Stepper label={t('set.typicalPeriod')} value={draft.typicalPeriod} step={1} min={0} max={14} error={errors.period}
                onChange={(n) => edit.set({ ...draft, typicalPeriod: n })} />
              <div>
                {toggle('alwaysUseTypical', t('set.alwaysTypical'))}
                {toggle('hormonal', t('set.hormonal'))}
                {profile.stage === 'cycling' && toggle('showFertile', t('set.showFertile'), t('fertile.caution'))}
                {profile.stage === 'cycling' && !young && toggle('showIntimacy', t('set.showIntimacy'))}
              </div>
            </>
          )}
          {toggle('showList', t('set.showList'))}
          <EditActions onCancel={() => { setErrors({}); edit.stop(); }} />
        </form>
      ) : (
        <>
          <Values rows={[
            ...(pregnant ? [] : [
              [t('set.typicalCycle'), days(profile.typicalCycle)],
              [t('set.typicalPeriod'), days(profile.typicalPeriod)],
              [t('set.alwaysTypical'), yes(profile.alwaysUseTypical)],
              [t('set.hormonal'), yes(profile.hormonal)],
              ...(profile.stage === 'cycling' ? [[t('set.showFertile'), yes(profile.showFertile)]] : []),
              ...(profile.stage === 'cycling' && !young ? [[t('set.showIntimacy'), yes(profile.showIntimacy)]] : []),
            ] as [string, ReactNode][]),
            [t('set.showList'), yes(current.showList)],
          ]} />
          {!pregnant && profile.stage === 'cycling' && profile.showFertile && <p className={css.muted}>{t('fertile.caution')}</p>}
          <Button variant="primary" data-edit onClick={edit.start}>{t('action.edit')}</Button>
          {!pregnant && <SettingsProducts />}
          <ModeSettings />
          {!young && <SexSettings />}
          {profile.bodySigns?.enabled ? (
            <Link href="/signs/" className={buttonClass()}>{t('signs.open')}</Link>
          ) : (
            <Button onClick={() => setSheet('signs')}>{t('signs.entry')}</Button>
          )}
          {!!profile.bodySigns && !young && <Button variant="plain" onClick={() => setSheet('delete')}>{t('signs.delete')}</Button>}
        </>
      )}
      {sheet === 'signs' && <OptInSheet onClose={() => setSheet(null)} />}
      {sheet === 'pin' && <PinAskSheet onClose={() => setSheet(null)} />}
      {sheet === 'delete' && <DeleteSigns onClose={() => setSheet(null)} />}
    </div>
  );
}

/** Choices that take effect at once and are undone with one tap. */
function DisplayView() {
  const { prefs } = useApp();
  const { t } = useI18n();
  const set = getStore().setPrefs;
  return (
    <div className={css.form}>
      <Choice label={t('set.language')} value={prefs.lang} onChange={(v) => v && void set({ lang: v })}
        options={[['en', 'English'], ['ml', 'മലയാളം']]} />
      <Choice label={t('set.theme')} value={prefs.theme} onChange={(v) => v && void set({ theme: v })}
        options={[['system', t('set.themeSystem')], ['light', t('set.themeLight')], ['dark', t('set.themeDark')]]} />
      <Switch label={t('set.discreet')} hint={t('set.discreetHint')} checked={prefs.discreet} onChange={(discreet) => void set({ discreet })} />
      <Switch label={t('set.checkInAuto')} hint={t('set.checkInAutoHint')} checked={prefs.checkInAuto !== false}
        onChange={(checkInAuto) => void set({ checkInAuto })} />
      <Choice label={t('set.temp')} hint={t('set.weightUnit')} value={prefs.tempUnit} onChange={(v) => v && void set({ tempUnit: v })}
        options={[['C', '°C'], ['F', '°F']]} />
      <Choice label={t('set.weekStart')} value={prefs.weekStart} onChange={(v) => v !== undefined && void set({ weekStart: v })}
        options={[[0, t('set.sunday')], [1, t('set.monday')]]} />
    </div>
  );
}

function PrivacyView() {
  const { prefs } = useApp();
  const { t } = useI18n();
  return (
    <div className={css.form}>
      <PinSettings />
      <Choice label={t('set.autoLock')} value={prefs.autoLockMin} onChange={(v) => v !== undefined && void getStore().setPrefs({ autoLockMin: v })}
        options={[[0, t('set.lockNow')], [1, t('set.lock1')], [5, t('set.lock5')]]} />
      <p className={css.muted}>{t('set.screenCover')}</p>
    </div>
  );
}

function DeleteAll() {
  const { t, lang } = useI18n();
  const [step, setStep] = useState<'closed' | 'ask' | 'confirm'>('closed');
  const [typed, setTyped] = useState('');
  const [ticked, setTicked] = useState(false);
  const ready = lang === 'en' ? typed.trim() === 'DELETE' : ticked;
  const close = () => {
    setStep('closed');
    setTyped('');
    setTicked(false);
  };
  return (
    <div className={css.form}>
      <p className={css.muted}>{t('set.deleteAllHint')}</p>
      <Button variant="warn" onClick={() => setStep('ask')}>{t('set.deleteAll')}</Button>
      {step === 'ask' && (
        <Sheet title={t('set.deleteAll')} onClose={close}>
          <p>{t('set.deleteAllHint')}</p>
          {lang === 'en' ? (
            <Field label={t('set.deleteType')} value={typed} autoComplete="off" autoCapitalize="characters" onChange={(e) => setTyped(e.target.value)} />
          ) : (
            <Switch label={t('set.deleteTick')} checked={ticked} onChange={setTicked} />
          )}
          <Actions>
            <Button onClick={close}>{t('action.cancel')}</Button>
            <Button variant="warn" disabled={!ready} onClick={() => setStep('confirm')}>{t('action.next')}</Button>
          </Actions>
        </Sheet>
      )}
      {step === 'confirm' && (
        <Confirm danger title={t('set.deleteAll')} body={t('set.deleteAllAsk')} confirm={t('set.deleteAll')}
          onClose={close} onConfirm={() => void getStore().eraseAll()} />
      )}
    </div>
  );
}

interface Row {
  title: string;
  Icon: LucideIcon;
  summary?: string;
  /** A view of this page, or another page. */
  view?: string;
  href?: string;
}

function Settings() {
  const { profile, prefs, today } = useApp();
  const { pinEnabled } = useStore();
  const { t, lang } = useI18n();
  const view = useSyncExternalStore(subscribe, () => location.hash.slice(1), () => '');
  const pregnancy = profile.stage === 'pregnant' || profile.pastPregnancies.length > 0 || !!profile.pregView;

  const backup = prefs.lastBackupAt
    ? t('backup.last', { date: formatDate(todayLocal(new Date(prefs.lastBackupAt)), lang) })
    : t('backup.never');
  const groups: [string, Row[]][] = [
    [t('set.aboutYou'), [
      { view: 'profile', title: t('set.profile'), Icon: User, summary: `${profile.name}, ${t(`stage.${profile.stage}`)}` },
      { view: 'cycle', title: t('set.cycle'), Icon: Repeat, summary: undefined },
      ...(profile.stage === 'cycling' && !isMinor(profile, today) ? [{ href: '/method/', title: t('set.contra'), Icon: HeartPulse }] : []),
      ...(pregnancy ? [{ view: 'pregnancy', title: t('set.pregPages'), Icon: Baby }] : []),
    ]],
    [t('set.careGroup'), [
      { href: '/visits/', title: t('nav.visits'), Icon: ClipboardList },
      { href: '/contacts/', title: t('nav.contacts'), Icon: Phone },
      { href: '/learn/', title: t('set.learn'), Icon: BookOpen },
    ]],
    [t('set.appGroup'), [
      { view: 'display', title: t('set.display'), Icon: Languages, summary: lang === 'ml' ? 'മലയാളം' : 'English' },
      { view: 'privacy', title: t('set.privacy'), Icon: Lock, summary: t(pinEnabled ? 'set.pinIsOn' : 'set.pinIsOff') },
      { view: 'reminders', title: t('rem.title'), Icon: Bell, summary: t('set.remSummary') },
      { view: 'backup', title: t('backup.title'), Icon: Archive, summary: backup },
      { view: 'install', title: t('install.title'), Icon: Download, summary: t('set.installSummary') },
      { href: '/about/', title: t('set.about'), Icon: Info },
      { view: 'erase', title: t('set.deleteAll'), Icon: Trash2 },
    ]],
  ];

  const views: Record<string, [string, ReactNode]> = {
    profile: [t('set.profile'), <ProfileView key="profile" />],
    cycle: [t('set.cycle'), <CycleView key="cycle" />],
    ...(pregnancy ? { pregnancy: [t('set.pregPages'), <PregSettings key="preg" />] as [string, ReactNode] } : {}),
    display: [t('set.display'), <DisplayView key="display" />],
    privacy: [t('set.privacy'), <PrivacyView key="privacy" />],
    reminders: [t('rem.title'), <div key="rem" className={css.form}><Reminders /></div>],
    backup: [t('backup.title'), (
      <div key="backup" className={css.form}>
        <MakeBackup />
        <h2 className="heading">{t('backup.restore')}</h2>
        <RestoreBackup />
      </div>
    )],
    install: [t('install.title'), <div key="install" className={css.form}><InstallHelp /></div>],
    erase: [t('set.deleteAll'), <DeleteAll key="erase" />],
  };
  const open = Object.hasOwn(views, view) ? views[view] : undefined;

  // Back to the row that was opened.
  const last = useRef(view);
  useEffect(() => {
    if (!view && last.current) document.querySelector<HTMLElement>(`[data-row="${last.current}"]`)?.focus();
    last.current = view;
  }, [view]);

  if (open) {
    const up = () => {
      if (canGoBack()) return history.back();
      history.replaceState({ lcDepth: 0 }, '', '/settings/');
      changed();
    };
    return (
      <>
        <TopBar title={open[0]} onBack={up} />
        <section id={view} aria-label={open[0]}>{open[1]}</section>
      </>
    );
  }

  return (
    <>
      <TopBar title={t('settings.title')} />
      {groups.map(([title, rows]) => (
        <section key={title} className={css.section}>
          <h2 className="heading">{title}</h2>
          <ul className={css.list}>
            {rows.map((row) => {
              const inside = (
                <>
                  <row.Icon size={22} strokeWidth={1.75} aria-hidden />
                  <span className={css.grow}>
                    {row.title}
                    {row.summary && <span className={css.sub}>{row.summary}</span>}
                  </span>
                  <ChevronRight size={20} strokeWidth={1.75} aria-hidden />
                </>
              );
              return (
                <li key={row.title}>
                  {row.href
                    ? <Link href={row.href} className={css.navRow}>{inside}</Link>
                    : <button type="button" className={css.navRow} data-row={row.view} onClick={() => openView(row.view!)}>{inside}</button>}
                </li>
              );
            })}
          </ul>
        </section>
      ))}
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['pages', 'extra']}>
      <Settings />
    </Strings>
  );
}
