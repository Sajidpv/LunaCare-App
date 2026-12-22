'use client';

/* Tightening times. It can only raise concern; it cannot say whether this is labour. */
import { X } from 'lucide-react';
import { useEffect, useState } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { CallButtons, PregPage, Title, usePregnancy } from '@/components/preg/common';
import { Button, cx } from '@/components/ui';
import { useI18n } from '@/i18n';
import { formatTime, timeLocal } from '@/lib/dates';
import { newId } from '@/lib/id';
import {
  contractionAlert, higherAlert, isPreterm, MAX_ROWS, rowsAlert, running, span, startRow, stopRow, undoTap,
} from '@/lib/pregnancy/tightenings';
import type { TighteningRow, TighteningRun } from '@/lib/types';
import { getStore } from '@/lib/useStore';

const TEXT = { preterm: 'pg.gate', long: 'pg.alertLong', six: 'pg.alertSix', five: 'pg.alertFive' } as const;
const put = (value: TighteningRun) => void getStore().commit([{ put: { kind: 'tightenings', value } }]);
const last = (run: TighteningRun) => run.rows.at(-1)?.s ?? Infinity;

const clockNow = () => Date.now();

function useNow(active: boolean) {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    if (!active) return;
    const timer = window.setInterval(() => setNow(Date.now()), 1000);
    return () => window.clearInterval(timer);
  }, [active]);
  return now;
}

function Timer() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const ageDays = usePregnancy()?.ageDays;
  const [open, setOpen] = useState(false);
  // An empty run is a new session; otherwise the one tapped last.
  const run = data.tightenings.filter((x) => x.profileId === profile.id).sort((a, b) => last(b) - last(a))[0];
  const rows = run?.rows ?? [];
  const on = running(rows);
  const now = useNow(on);
  const at = Math.max(now, rows.at(-1)?.s ?? 0);
  const seen = higherAlert(run?.alert, rowsAlert(rows, at)) as TighteningRun['alert'] | null;

  useEffect(() => {
    if (run && seen && seen !== run.alert) put({ ...run, alert: seen });
  }, [run, seen]);

  const save = (next: TighteningRow[]) => {
    const base = run ?? { id: newId(), profileId: profile.id, date: today, rows: [] };
    const alert = higherAlert(base.alert, rowsAlert(next, clockNow())) as TighteningRun['alert'] | null;
    put({ ...base, date: today, rows: next, ...(alert ? { alert } : {}) });
  };
  const tap = () => save(on ? stopRow(rows, clockNow()) : startRow(rows, clockNow()));
  const clock = (ms: number) => formatTime(timeLocal(new Date(ms)), lang);

  if (isPreterm(ageDays) && !open) {
    return (
      <div className={cx(css.section, css.stack)}>
        <p><strong>{t('pg.gate')}</strong></p>
        <CallButtons />
        <Button variant="plain" onClick={() => setOpen(true)}>{t('pg.gateOpen')}</Button>
      </div>
    );
  }
  const alert = contractionAlert(rows, at, ageDays, run?.alert);
  return (
    <>
      <div className={cx(css.section, css.stack)}>
        <p className={cx(css.panel, alert ? [css.warnPanel, css.alert].join(' ') : '')} role={alert ? 'alert' : undefined} data-testid="timer-alert">
          {t(alert ? TEXT[alert] : 'pg.alertNone')}
        </p>
        <Button variant="primary" wide className={css.big} disabled={!on && rows.length >= MAX_ROWS} onClick={tap}>
          {t(on ? 'pg.tStop' : 'pg.tStart')}
        </Button>
        {on && <p className="title">{span(at - rows[rows.length - 1].s)}</p>}
        {rows.length >= MAX_ROWS && <p>{t('pg.tFull')}</p>}
        {!!rows.length && <Button onClick={() => save(undoTap(rows))}>{t('pg.undo')}</Button>}
      </div>
      <ul className={cx(css.list, css.section)}>
        {rows.map((r, i) => (
          <li key={`${r.s}-${i}`} className={css.row}>
            <span className={css.grow}>
              {t('pg.tRow', { time: clock(r.s) })}
              <span className={css.sub}>
                {[
                  r.e !== undefined && t('pg.tLength', { len: span(r.e - r.s) }),
                  i > 0 && t('pg.tGap', { gap: span(r.s - rows[i - 1].s) }),
                ].filter(Boolean).join(', ')}
              </span>
            </span>
            <Button variant="icon" aria-label={t('pg.tDelete', { time: clock(r.s) })} onClick={() => save(rows.filter((_, j) => j !== i))}>
              <X size={22} strokeWidth={1.75} aria-hidden />
            </Button>
          </li>
        )).reverse()}
      </ul>
      <p className={css.section}><strong>{t('pg.doNotWait')}</strong></p>
      <CallButtons />
      {!!rows.length && (
        <div className={css.section}>
          <Button onClick={() => put({ id: newId(), profileId: profile.id, date: today, rows: [] })}>{t('pg.tNew')}</Button>
        </div>
      )}
    </>
  );
}

export default function Page() {
  return <PregPage title={<Title id="pg.timer" />}><Timer /></PregPage>;
}
