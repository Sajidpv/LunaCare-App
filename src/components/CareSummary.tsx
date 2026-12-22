'use client';

import { translate, useI18n, type Key, type Lang, type Params } from '@/i18n';
import { careSummary, NO_CARE, type CareOptions as Options } from '@/lib/careSummary';
import { formatDate, formatTime } from '@/lib/dates';
import { useApp } from './AppShell';
import css from './app.module.css';
import { Button, Switch } from './ui';

export { NO_CARE };

/** All off until she ticks them. */
export function CareOptions({ value, onChange }: { value: Options; onChange: (v: Options) => void }) {
  const { data, profile } = useApp();
  const { t } = useI18n();
  const toggle = (key: 'visits' | 'preg' | 'moves' | 'asha', label: Key) => (
    <Switch label={t(label)} checked={value[key]} onChange={(on) => onChange({ ...value, [key]: on, ...(key === 'visits' ? { hidden: [] } : {}) })} />
  );
  return (
    <>
      {toggle('visits', 'care.sumVisits')}
      {profile.stage === 'pregnant' && toggle('preg', 'care.sumPreg')}
      {profile.stage === 'pregnant' && value.preg && toggle('moves', 'care.sumMoves')}
      {data.ashaLog.some((a) => a.profileId === profile.id) && toggle('asha', 'care.sumAsha')}
    </>
  );
}

export function CareSummary({ options, lang, onHide }: { options: Options; lang: Lang; onHide: (id: string) => void }) {
  const { data, profile, today } = useApp();
  const { t } = useI18n();
  const s = (key: Key, params?: Params) => translate(lang, key, params);
  const date = (d: string) => formatDate(d, lang, { day: 'numeric', month: 'short', year: 'numeric' });
  const { visits, preg, asha } = careSummary(data, profile, today, options);
  const list = (title: Key, rows: string[]) =>
    rows.length > 0 && (
      <>
        <h2 className="heading">{s(title)}</h2>
        <ul>{rows.map((r, i) => <li key={i}>{r}</li>)}</ul>
      </>
    );
  return (
    <>
      {visits && (
        <>
          <h2 className="heading">{s('care.sumVisits')}</h2>
          <ul>
            {visits.list.map((v) => (
              <li key={v.id}>
                {[date(v.date), v.place, v.reason, v.said].filter(Boolean).join(', ')}
                <div data-noprint>
                  <Button variant="plain" className={css.summary} onClick={() => onHide(v.id)}>{t('care.sumRemove', { date: date(v.date) })}</Button>
                </div>
              </li>
            ))}
          </ul>
          {list('care.sumTests', visits.tests)}
          {visits.next && <p>{s('care.nextValue', { date: date(visits.next) })}</p>}
          {list('care.sumAsks', visits.asks)}
        </>
      )}
      {preg && (
        <>
          <h2 className="heading">{s('care.sumPreg')}</h2>
          <p>{s('care.sumWeek', { week: preg.progress.week, day: preg.progress.day, date: date(preg.progress.dueDate) })} {s(preg.basis === 'lmp' ? 'care.sumLmp' : 'care.sumDue')}</p>
          {list('care.sumChecks', preg.checks.map((p) => `${date(p.start)}: ${p.title}`))}
          {list('care.sumBleed', preg.bleeding.map((l) => s('care.sumBleedRow', {
            date: date(l.date), flow: l.flow ? s(`flow.${l.flow}`) : '–', pain: l.pain === undefined ? '–' : s(`pain.${l.pain}`),
          })))}
          {preg.moves.length > 0 && (
            <>
              {list('care.sumMoves', preg.moves.map((m) => `${date(m.date)}, ${s('care.sumMoveRow', { time: formatTime(m.time, lang), min: m.minutes, n: m.taps })}`))}
              <p>{s('care.sumMovesNote')}</p>
            </>
          )}
        </>
      )}
      {list('care.sumAsha', asha.map((a) => [date(a.date), s(`care.type.${a.type}`), a.told, a.advised].filter(Boolean).join(', ')))}
    </>
  );
}
