'use client';

/* What one calendar date offers. Only what makes sense for that date; every change has Undo. */
import { useState } from 'react';
import { useI18n } from '@/i18n';
import { CLOSE_STARTS_DAYS, MAX_PERIOD_DAYS } from '@/lib/cycle/periods';
import { diffDays, formatDate } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { ISODate, Period } from '@/lib/types';
import { useApp } from './AppShell';
import css from './app.module.css';
import { LogSheet, PeriodSheet } from './lazy';
import { PlanSheet } from './Plans';
import { Button } from './ui';
import { usePeriodSave } from './usePeriods';

/** `inPeriod` is the period drawn on this date, if there is one. */
export function DayActions({ date, inPeriod }: { date: ISODate; inPeriod?: Period }) {
  const { data, profile, today, run, toast } = useApp();
  const { t, lang } = useI18n();
  const { save, dialogs } = usePeriodSave();
  const [open, setOpen] = useState<'log' | 'edit' | 'plan' | null>(null);
  const [editing, setEditing] = useState<Period>();

  const pregnant = profile.stage === 'pregnant';
  const past = date <= today;
  const periods = data.periods.filter((p) => p.profileId === profile.id).sort((a, b) => a.start.localeCompare(b.start));
  const hasLog = data.logs.some((l) => l.profileId === profile.id && l.date === date);

  // The period this date could be the last day of: the latest one started by then.
  const before = periods.filter((p) => p.start <= date).at(-1);
  const length = before ? diffDays(date, before.start) + 1 : 0;
  const endable =
    !pregnant && past && before && before.end !== date &&
    length <= (before.end ? CLOSE_STARTS_DAYS : MAX_PERIOD_DAYS) ? before : undefined;
  // Only the latest period can still be going on.
  const reopenable =
    !pregnant && inPeriod?.end && inPeriod === periods.at(-1) && diffDays(today, inPeriod.start) < MAX_PERIOD_DAYS ? inPeriod : undefined;

  const attempt = (period: Period, message: string) => {
    const failed = save(period, message);
    if (failed) toast(failed);
  };
  const said = formatDate(date, lang);
  const end = (period: Period) => {
    const next: Period = { ...period, end: date };
    delete next.bleedThrough;
    attempt(next, t('today.ended', { date: said }));
  };
  const reopen = (period: Period) => {
    const next: Period = { ...period, bleedThrough: today };
    delete next.end;
    run([{ put: { kind: 'periods', value: next } }], t('today.noted'));
  };

  return (
    <div className={css.stack} data-testid="day-actions">
      {past && <Button onClick={() => setOpen('log')}>{t(hasLog ? 'calendar.editLog' : 'calendar.logDay')}</Button>}
      {!pregnant && past && !inPeriod && (
        <Button onClick={() => attempt({ id: newId(), profileId: profile.id, start: date }, t('today.started', { date: said }))}>
          {t('calendar.addPeriod')}
        </Button>
      )}
      {endable && <Button onClick={() => end(endable)}>{t('calendar.endPeriod')}</Button>}
      {past && inPeriod && (
        <>
          <Button onClick={() => { setEditing(inPeriod); setOpen('edit'); }}>{t('today.changeDates')}</Button>
          <Button variant="plain" onClick={() => run([{ remove: { kind: 'periods', id: inPeriod.id } }], t('period.deleted'))}>
            {t('period.delete')}
          </Button>
          {reopenable && <Button variant="plain" onClick={() => reopen(reopenable)}>{t('calendar.reopen')}</Button>}
        </>
      )}
      {date >= today && (
        <Button variant="plain" onClick={() => setOpen('plan')}>{t(pregnant ? 'preg.addAppointment' : 'calendar.plan')}</Button>
      )}
      {open === 'log' && <LogSheet date={date} onClose={() => setOpen(null)} />}
      {open === 'edit' && <PeriodSheet period={editing} onClose={() => setOpen(null)} />}
      {open === 'plan' && <PlanSheet date={date} onClose={() => setOpen(null)} />}
      {dialogs}
    </div>
  );
}
