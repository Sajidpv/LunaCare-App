'use client';

/* The app cannot alert while closed, so reminders go to her phone's own calendar. */
import { CircleAlert } from 'lucide-react';
import { useState } from 'react';
import { Points, Steps } from './Points';
import { Strings, translate, useI18n } from '@/i18n';
import { adultGate, contraDates } from '@/lib/contra';
import { currentUse } from '@/lib/cycle/method';
import { addDays } from '@/lib/dates';
import { estimate, forecast } from '@/lib/cycle/estimate';
import { activeItems } from '@/lib/daily';
import { download, holdLock } from '@/lib/device';
import {
  buildIcs, expectedPeriodEvent, listItemEvent, medicineEvents, planEvent, type IcsEvent,
} from '@/lib/ics';
import { useApp } from './AppShell';
import css from './app.module.css';
import { ExportAgain } from './lazy';
import { Safety } from './Safety';
import { Button, cx, Field, Switch } from './ui';
import { useItemName } from './useItemName';

function MethodSwitch(props: { checked: boolean; onChange: (on: boolean) => void }) {
  const { t } = useI18n();
  return <Switch label={t('contra.healthDate')} {...props} />;
}

export function Reminders() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const name = useItemName();
  const [title, setTitle] = useState('');
  const [expected, setExpected] = useState(false);
  const [medicines, setMedicines] = useState(false);
  const [plans, setPlans] = useState(false);
  const [method, setMethodDates] = useState(false);
  const [times, setTimes] = useState<Record<string, string>>({});
  const [message, setMessage] = useState<string>();

  const next =
    profile.stage === 'pregnant'
      ? undefined
      : forecast(estimate(data.periods.filter((p) => p.profileId === profile.id), profile), today)?.windows[0];
  // Meals get no reminder.
  const items = activeItems(data, profile.id).filter(
    (i) => i.kind !== 'meal' && !(profile.stage === 'pregnant' && i.kind === 'change'),
  );

  const dates = profile.stage === 'pregnant' || adultGate(profile, today) === 'hidden' ? [] : contraDates(currentUse(profile), today);
  const save = () => {
    const heading = title.trim() || t('rem.defaultTitle');
    const events: IcsEvent[] = [];
    if (expected && next) events.push(expectedPeriodEvent(profile.id, next, heading, t('estimate.short')));
    if (medicines) {
      for (const m of data.items) {
        if (m.profileId === profile.id && m.kind === 'medicine' && !m.archived) {
          events.push(...medicineEvents(m, today, heading));
        }
      }
    }
    if (plans) {
      for (const p of data.plans) {
        if (p.profileId === profile.id && p.end >= today) events.push(planEvent(p, heading));
      }
    }
    if (method) {
      for (const d of dates) {
        // The title says nothing about the method: her calendar may be seen by others.
        for (const before of d.what === 'shot' ? [14, 3, 0] : d.what === 'replace' ? [60, 7] : [0]) {
          const on = addDays(d.date, -before);
          if (on >= today) events.push({ uid: `health-${profile.id}-${d.what}-${d.date}-${before}@thinkal`, title: translate(lang, 'contra.healthDate'), start: on });
        }
      }
    }
    for (const item of items) {
      if (times[item.id]) events.push(listItemEvent(item.id, times[item.id], today, heading));
    }
    if (!events.length) return setMessage(t('rem.nothing'));
    holdLock();
    download('lunacare-reminders.ics', buildIcs(events, new Date()), 'text/calendar');
    setMessage(t('rem.saved'));
  };

  return (
    <>
      <div className={cx(css.panel, css.warnPanel)}><Points Icon={CircleAlert} text={[t('rem.cannot'), t('rem.sync')]} /></div>
      <Steps items={[t('rem.s1'), t('rem.s2'), t('rem.s3')]} />
      <Field label={t('rem.eventTitle')} value={title} placeholder={t('rem.defaultTitle')} maxLength={80} onChange={(e) => setTitle(e.target.value)} />
      <div>
        {next && <Switch label={t('rem.expected')} checked={expected} onChange={setExpected} />}
        <Switch label={t('rem.medicines')} checked={medicines} onChange={setMedicines} />
        <Switch label={t('rem.plans')} checked={plans} onChange={setPlans} />
        {!!dates.length && <Strings need={['contra']}><MethodSwitch checked={method} onChange={setMethodDates} /></Strings>}
      </div>
      {next && <Safety />}
      {medicines && data.items.some((i) => i.profileId === profile.id && i.pack?.type === '21' && !i.archived) && <ExportAgain />}
      <details>
        <summary className={css.summary}>{t('rem.list')}</summary>
        <div className={css.form}>
          {items.map((item) => (
            <Field key={item.id} label={t('rem.timeFor', { name: name(item) })} type="time" value={times[item.id] ?? ''}
              onChange={(e) => setTimes({ ...times, [item.id]: e.target.value })} />
          ))}
        </div>
      </details>
      <Button variant="primary" onClick={save}>{t('rem.export')}</Button>
      {message && <p role="status">{message}</p>}
    </>
  );
}
