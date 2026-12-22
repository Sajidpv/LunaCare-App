'use client';

import Link from 'next/link';
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { PregPage, Title, usePregnancy } from '@/components/preg/common';
import { Actions, Button, buttonClass, cx, DateField, Sheet, Switch } from '@/components/ui';
import { useI18n } from '@/i18n';
import { formatDate, formatRange } from '@/lib/dates';
import { download, holdLock } from '@/lib/device';
import { buildIcs, planEvent } from '@/lib/ics';
import { newId } from '@/lib/id';
import { BIRTH_ITEMS, checkWindows, VISITS } from '@/lib/pregnancy/checks';
import type { Plan } from '@/lib/types';
import { getStore } from '@/lib/useStore';

function DateSheet({ n, plan, onClose }: { n: 1 | 2 | 3 | 4; plan?: Plan; onClose: () => void }) {
  const { profile, today, run } = useApp();
  const { t } = useI18n();
  const [date, setDate] = useState(plan?.start ?? '');
  const max = `${Number(today.slice(0, 4)) + 5}-12-31`;
  const save = () => {
    const value: Plan = {
      id: plan?.id ?? newId(), profileId: profile.id, title: plan?.title ?? t('pg.visitTitle', { n }),
      start: date, end: date, kind: 'appointment', slot: VISITS[n - 1].slot, ...(plan?.done ? { done: true } : {}),
    };
    run([{ put: { kind: 'plans', value } }], t('today.noted'));
    onClose();
  };
  return (
    <Sheet title={t('pg.addDate')} onClose={onClose}>
      <DateField label={t('pg.date')} value={date} max={max} onChange={setDate} />
      <Actions>
        <Button onClick={onClose}>{t('action.close')}</Button>
        <Button variant="primary" disabled={!date || date > max} onClick={save}>{t('action.save')}</Button>
      </Actions>
    </Sheet>
  );
}

function Checks() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const progress = usePregnancy();
  const [adding, setAdding] = useState<1 | 2 | 3 | 4 | null>(null);
  const mine = data.plans.filter((p) => p.profileId === profile.id);
  // Without dates there are no windows, but a date can still be added.
  const rows = progress
    ? checkWindows(progress.lmp, mine, today)
    : VISITS.map((v) => ({ slot: v.slot, from: '', to: '', plan: mine.find((p) => p.slot === v.slot), passed: false }));
  const ticked = profile.birthPlan ?? [];
  const calendar = (plan: Plan) => {
    holdLock();
    download('lunacare-reminders.ics', buildIcs([planEvent(plan, t('care.reminder'))], new Date()), 'text/calendar');
  };

  return (
    <>
      <p>{t('pg.checksFirst')}</p>
      {rows.map((row, i) => {
        const n = (i + 1) as 1 | 2 | 3 | 4;
        return (
          <section key={row.slot} className={cx(css.section, css.panel)} data-slot={row.slot}>
            <h2 className="heading">{t(`pg.v${n}`)}</h2>
            {row.from && <p className={css.muted}>{formatRange(row.from, row.to, lang)}</p>}
            <p>{t(`pg.v${n}has`)}</p>
            {row.passed && <p><strong>{t('pg.canGo')}</strong></p>}
            {row.plan && (
              <>
                <p>{t('pg.booked', { date: formatDate(row.plan.start, lang) })}</p>
                <Switch label={t('pg.done')} checked={!!row.plan.done}
                  onChange={(done) => void getStore().commit([{ put: { kind: 'plans', value: { ...row.plan!, done } } }])} />
              </>
            )}
            <div className={css.links}>
              <Button onClick={() => setAdding(n)}>{t('pg.addDate')}</Button>
              {row.plan && <Button onClick={() => calendar(row.plan!)}>{t('pg.toCalendar')}</Button>}
              <Link href="/visits/?add=1" className={buttonClass()}>{t('pg.said')}</Link>
            </div>
          </section>
        );
      })}
      <div className={css.section}>
        {([1, 2, 3, 4, 5] as const).map((n) => <p key={n}>{t(`pg.n${n}`)}</p>)}
      </div>
      <section className={css.section}>
        <h2 className="heading">{t('pg.birth')}</h2>
        {BIRTH_ITEMS.map((id) => (
          <Switch key={id} label={t(`pg.b.${id}`)} checked={ticked.includes(id)}
            onChange={(on) => void getStore().commit([{ put: { kind: 'profiles', value: { ...profile, birthPlan: on ? [...ticked, id] : ticked.filter((x) => x !== id) } } }])} />
        ))}
      </section>
      {adding && <DateSheet n={adding} plan={rows[adding - 1].plan} onClose={() => setAdding(null)} />}
    </>
  );
}

export default function Page() {
  return <PregPage title={<Title id="pg.checks" />}><Checks /></PregPage>;
}
