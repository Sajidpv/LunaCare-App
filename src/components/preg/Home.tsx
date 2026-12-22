'use client';

/* The pregnancy part of Today. */
import Link from 'next/link';
import { useState, type ReactNode } from 'react';
import { useI18n, type Key } from '@/i18n';
import { formatDate, formatRange } from '@/lib/dates';
import { PAST_41_DAYS, weekBand } from '@/lib/pregnancy/weeks';
import type { PregView } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Safety } from '../Safety';
import { PregnancyDates, type Basis, pregnancyRange } from '../Pregnancy';
import { Button, buttonClass, cx, Switch } from '../ui';
import { usePregnancy, viewOf, WhenToCall } from './common';

export default function Home({ onStop, top }: { onStop: () => void; top: ReactNode }) {
  const { data, profile, prefs, today, run, toast } = useApp();
  const { t, lang } = useI18n();
  const [basis, setBasis] = useState<Basis>('lmp');
  const [date, setDate] = useState('');
  const progress = usePregnancy();
  const view = viewOf(profile);
  const appointments = data.plans
    .filter((p) => p.profileId === profile.id && p.end >= today)
    .sort((a, b) => a.start.localeCompare(b.start));
  const band = progress && weekBand(progress.week);
  const hideWeek = () => {
    const value = { ...profile, pregView: { ...view, week: false } satisfies PregView };
    void getStore().commit([{ put: { kind: 'profiles', value } }]).then((ok) => ok && toast(t('pg.hidden')));
  };
  const saveDates = () => {
    const { min, max } = pregnancyRange(basis, today);
    if (date < min || date > max) return;
    run([{ put: { kind: 'profiles', value: { ...profile, pregnancy: { basis, date, startedOn: today } } } }], t('today.noted'));
  };
  const link = (href: string, label: string) => <Link href={href} className={buttonClass()}>{label}</Link>;

  return (
    <>
      <WhenToCall />
      {top}
      {progress ? (
        <>
          <h1 className={cx('statement', css.statement)}>
            {view.week ? t('status.pregnant', { week: progress.week, day: progress.day }) : t('pg.plainTitle')}
          </h1>
          {view.week && (
            <p className={css.lead}>{t('preg.due', { date: formatDate(progress.dueDate, lang, { day: 'numeric', month: 'long', year: 'numeric' }) })}</p>
          )}
          {view.week && view.baby && !prefs.discreet && (
            <div className={css.progress} role="img" aria-label={t('weave.pregnancy', { week: progress.week })}>
              {Array.from({ length: 40 }, (_, i) => <span key={i} className={i < progress.week ? css.past : undefined} />)}
            </div>
          )}
          {view.week && <Safety />}
          {!view.baby && view.week && <Switch label={t('pg.hideWeek')} checked={false} onChange={hideWeek} />}
          {progress.ageDays >= PAST_41_DAYS && <p className={cx(css.section, css.panel, css.warnPanel)}>{t('pg.past41')}</p>}
          {progress.contactHospital && <p className={cx(css.section, css.panel, css.warnPanel)}>{t('preg.past')}</p>}
          {view.baby && !prefs.discreet && band !== null && (
            <Link href="/weeks/" className={cx(css.section, css.panel, css.cardLink)}>
              <strong>{t('pg.thisWeek')}</strong>
              <span className={css.block}>{t(`wk.${band}.baby` as Key)}</span>
              {band !== 'w41' && <span className={css.block}>{t(`wk.${band}.you` as Key)}</span>}
            </Link>
          )}
        </>
      ) : (
        <div className={css.stack}>
          <h1 className={cx('statement', css.statement)}>{t(profile.pregnancy ? 'preg.invalid' : 'preg.dates')}</h1>
          <PregnancyDates basis={basis} date={date} today={today} onChange={(b, d) => { setBasis(b); setDate(d); }} />
          <Button variant="primary" disabled={!date} onClick={saveDates}>{t('action.save')}</Button>
        </div>
      )}
      {!prefs.discreet && <p className={cx(css.section, css.panel, css.alert)}>{t('preg.warning')}</p>}
      <section className={css.section}>
        <h2 className="heading">{t('preg.appointments')}</h2>
        {!appointments.length && <p className={css.muted}>{t('preg.noAppointments')}</p>}
        <ul className={css.list}>
          {appointments.map((a) => (
            <li key={a.id} className={css.row}>
              <span className={css.grow}>{a.title}<span className={css.sub}>{formatRange(a.start, a.end, lang)}</span></span>
            </li>
          ))}
        </ul>
        <Link href="/calendar/" className={buttonClass()}>{t('preg.addAppointment')}</Link>
      </section>
      <div className={cx(css.section, css.links)}>
        {view.baby && link('/weeks/', t('pg.pagesTitle'))}
        {(!progress || progress.week >= 16) && link('/weeks/moves/', t('pg.moves'))}
        {!progress || progress.week >= 20
          ? link('/weeks/timer/', t('pg.timer'))
          : <WhenToCall label={t('pg.timerEarly')} />}
        {link('/weeks/checks/', t('pg.checks'))}
        {link('/weeks/food/', t('pg.food'))}
        {link('/kit/', t('nav.medicines'))}
        {link('/visits/', t('nav.visits'))}
        {link('/contacts/', t('nav.contacts'))}
      </div>
      <div className={css.section}>
        <Button onClick={onStop}>{t('preg.stop')}</Button>
      </div>
    </>
  );
}
