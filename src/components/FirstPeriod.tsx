'use client';

/* Before the first period: a rough window of months, getting ready, and when to see a doctor. */
import { useState } from 'react';
import { Points } from './Points';
import { useI18n } from '@/i18n';
import { formatDate } from '@/lib/dates';
import { outlook } from '@/lib/firstPeriod';
import { newId } from '@/lib/id';
import { READY, type Profile, type Puberty } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from './AppShell';
import css from './app.module.css';
import { monthOptions, withWho, yearOptions } from './FamilyFields';
import { PeriodSheet } from './lazy';
import { useOutlookText } from './outlookText';
import { Safety } from './Safety';
import { Actions, Button, cx, Select, Sheet, Switch } from './ui';
import { usePeriodSave } from './usePeriods';

const save = (profile: Profile) => void getStore().commit([{ put: { kind: 'profiles', value: profile } }]);

/** A month and a year; it counts only when both are chosen and not in the future. */
function MonthField(props: { label: string; value?: string; today: string; from: number; onChange: (v?: string) => void }) {
  const { t, lang } = useI18n();
  const [month, setMonth] = useState(props.value ? String(Number(props.value.slice(5))) : '');
  const [year, setYear] = useState(props.value?.slice(0, 4) ?? '');
  const set = (m: string, y: string) => {
    setMonth(m);
    setYear(y);
    const ym = m && y ? `${y}-${m.padStart(2, '0')}` : undefined;
    props.onChange(ym && ym <= props.today.slice(0, 7) ? ym : undefined);
  };
  return (
    <fieldset className={css.bare}>
      <legend>{props.label}</legend>
      <div className={css.pair}>
        <Select label={t('first.month')} value={month} options={monthOptions(lang, t('family.skip'))} onChange={(v) => set(v, year)} />
        <Select label={t('first.year')} value={year} options={yearOptions(props.from, Number(props.today.slice(0, 4)), t('family.skip'))} onChange={(v) => set(month, v)} />
      </div>
    </fieldset>
  );
}

function SignsSheet({ onClose }: { onClose: () => void }) {
  const { profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const year = Number(today.slice(0, 4));
  const [s, setS] = useState<Puberty>(profile.puberty ?? {});
  const [birthMonth, setBirthMonth] = useState(profile.birthMonth);
  const [birthYear, setBirthYear] = useState(profile.birthYear);
  const submit = () => {
    const puberty = Object.fromEntries(Object.entries(s).filter(([, v]) => v !== undefined && v !== false)) as Puberty;
    run([{ put: { kind: 'profiles', value: withWho({ ...profile, puberty }, { relation: profile.relation, birthMonth, birthYear }) } }], t('today.noted'));
    onClose();
  };
  return (
    <Sheet title={t('first.signs')} onClose={onClose}>
      <p className={css.muted}>{t('first.allOptional')}</p>
      <div className={css.pair}>
        <Select label={t('family.birthMonth')} value={String(birthMonth ?? '')} options={monthOptions(lang, t('family.skip'))}
          onChange={(v) => setBirthMonth(v ? Number(v) : undefined)} />
        <Select label={t('family.birthYear')} value={String(birthYear ?? '')} options={yearOptions(year - 25, year, t('family.skip'))}
          onChange={(v) => setBirthYear(v ? Number(v) : undefined)} />
      </div>
      <MonthField label={t('first.breast')} value={s.breast} today={today} from={year - 10} onChange={(breast) => setS({ ...s, breast })} />
      <MonthField label={t('first.discharge')} value={s.discharge} today={today} from={year - 5} onChange={(discharge) => setS({ ...s, discharge })} />
      <div>
        <Switch label={t('first.hair')} checked={!!s.hair} onChange={(hair) => setS({ ...s, hair })} />
        <Switch label={t('first.spurt')} checked={!!s.spurt} onChange={(spurt) => setS({ ...s, spurt })} />
      </div>
      <Select label={t('first.motherAge')} value={String(s.motherAge ?? '')}
        options={[['', t('family.skip')], ...Array.from({ length: 11 }, (_, i) => [String(i + 8), String(i + 8)] as const)]}
        onChange={(v) => setS({ ...s, motherAge: v ? Number(v) : undefined })} />
      <Actions>
        <Button onClick={onClose}>{t('action.close')}</Button>
        <Button variant="primary" onClick={submit}>{t('action.save')}</Button>
      </Actions>
    </Sheet>
  );
}

export function FirstPeriod() {
  const { profile, today } = useApp();
  const { t, lang } = useI18n();
  const outlookText = useOutlookText();
  const { save: savePeriod, dialogs } = usePeriodSave();
  const [sheet, setSheet] = useState<'signs' | 'other' | null>(null);
  const o = outlook(profile, today);
  const ready = profile.puberty?.ready ?? [];

  return (
    <>
      <h1 className={cx('title', css.statement)}>{outlookText(o)}</h1>
      <div className={css.stack} aria-live="polite">
        {o.confidence !== 'none' && <p><strong>{t(`first.confidence.${o.confidence}`)}</strong></p>}
        {o.confidence === 'none' && <p className={css.muted}>{t(o.basis === 'age' ? 'first.whyAge' : 'first.whyUnknown')}</p>}
        {o.reasons.length > 0 && <p className={css.muted}>{o.reasons.map((r) => t(`first.why.${r}`)).join(' ')}</p>}
      </div>
      <Safety />
      {o.doctor.length > 0 && (
        <div className={cx(css.panel, css.warnPanel)} data-testid="first-doctor">
          <h2 className="heading">{t('flag.mention')}</h2>
          {o.doctor.map((d) => <p key={d}>{t(`first.see.${d}`)}</p>)}
        </div>
      )}
      <div className={cx(css.section, css.stack)}>
        <Button variant="primary" wide onClick={() => savePeriod({ id: newId(), profileId: profile.id, start: today }, t('today.started', { date: formatDate(today, lang) }))}>
          {t('first.started')}
        </Button>
        <Button variant="plain" onClick={() => setSheet('other')}>{t('today.otherDay')}</Button>
        <Button wide onClick={() => setSheet('signs')}>{t('first.signs')}</Button>
      </div>

      <section className={css.section}>
        <h2 className="heading">{t('first.ready')}</h2>
        <div>
          {READY.map((id) => (
            <Switch key={id} label={t(`first.ready.${id}`)} hint={t(`first.ready.${id}How`)} checked={ready.includes(id)}
              onChange={(on) => save({ ...profile, puberty: { ...profile.puberty, ready: on ? [...ready, id] : ready.filter((x) => x !== id) } })} />
          ))}
        </div>
      </section>
      <section className={cx(css.section, css.panel)}>
        <h2 className="heading">{t('first.parents')}</h2>
        <Points text={[t('first.parentTalk'), t('first.parentPrivacy'), t('first.parentDoctor')]} />
      </section>
      {sheet === 'signs' && <SignsSheet onClose={() => setSheet(null)} />}
      {sheet === 'other' && <PeriodSheet onClose={() => setSheet(null)} />}
      {dialogs}
    </>
  );
}
