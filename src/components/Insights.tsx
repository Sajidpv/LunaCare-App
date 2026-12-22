'use client';

/*
 * Charts of what was logged: one series each, a one-line reading, a table and an empty
 * state. They count and average; they never relate one thing to another.
 */
import { useState, type ReactNode } from 'react';
import { useI18n, type Key } from '@/i18n';
import { summary, visibleContent } from '@/lib/bodysigns';
import { pregnancyProgress } from '@/lib/cycle/pregnancy';
import { addDays, formatDate } from '@/lib/dates';
import { average, byCycleDay, energy, frequency, habits, lengths, sleep } from '@/lib/insights';
import type { MoodId } from '@/lib/types';
import { useApp } from './AppShell';
import css from './app.module.css';
import { Button, cx } from './ui';
import { useSymptomName } from './useSymptomName';

interface Row {
  label: string;
  value?: number;
  /** A second amount stacked above, drawn as an outline. */
  open?: number;
  text: string;
}

interface FrameProps {
  id: string;
  title: string;
  /** Absent when there is nothing to draw. */
  reading?: string;
  empty: string;
}

function DataTable({ title, rows }: { title: string; rows: Row[] }) {
  const { t } = useI18n();
  return (
    <details className={css.details}>
      <summary className="small">{t('cycles.table')}</summary>
      <table className={css.table}>
        <caption className={css.sr}>{title}</caption>
        <tbody>
          {rows.map((r, i) => <tr key={i}><th scope="row">{r.label}</th><td>{r.text}</td></tr>)}
        </tbody>
      </table>
    </details>
  );
}

function Frame(props: FrameProps & { children: ReactNode }) {
  return (
    <section className={cx(css.section, css.panel)} data-chart={props.id}>
      <h3 className="heading">{props.title}</h3>
      {props.reading === undefined ? <p className={css.muted}>{props.empty}</p> : (
        <>
          <p>{props.reading}</p>
          {props.children}
        </>
      )}
    </section>
  );
}

function Columns(props: FrameProps & { rows: Row[]; mean?: number; max?: number }) {
  const { rows, mean } = props;
  const top = props.max ?? Math.max(1, ...rows.map((r) => (r.value ?? 0) + (r.open ?? 0)));
  const height = (v: number) => (v / top) * 92;
  return (
    <Frame {...props}>
      <svg className={css.columnsChart} viewBox={`0 0 ${rows.length * 10} 100`} preserveAspectRatio="none" role="img" aria-label={`${props.title}. ${props.reading ?? ''}`}>
        {rows.map((r, i) => (
          <g key={i}>
            <title>{`${r.label}: ${r.text}`}</title>
            {!!r.value && <rect x={i * 10 + 1.5} y={100 - height(r.value)} width={7} height={height(r.value)} rx={1} />}
            {!!r.open && <rect className={css.open} x={i * 10 + 1.5} y={100 - height((r.value ?? 0) + r.open)} width={7} height={Math.max(1, height(r.open) - 2)} />}
          </g>
        ))}
        <line x1={0} x2={rows.length * 10} y1={100} y2={100} />
        {mean !== undefined && <line className={css.mean} x1={0} x2={rows.length * 10} y1={100 - height(mean)} y2={100 - height(mean)} />}
      </svg>
      <div className={css.ends} aria-hidden><span>{rows[0]?.label}</span><span>{rows.at(-1)?.label}</span></div>
      <DataTable title={props.title} rows={rows} />
    </Frame>
  );
}

/** Longest bar first; the number is written beside each. */
function Ranked(props: FrameProps & { rows: Row[]; first?: number }) {
  const { t } = useI18n();
  const [all, setAll] = useState(false);
  const first = props.first ?? 6;
  const top = Math.max(1, ...props.rows.map((r) => r.value ?? 0));
  return (
    <Frame {...props}>
      {props.rows.slice(0, all ? undefined : first).map((r) => (
        <div key={r.label} className={css.rankRow}>
          <span>{r.label}</span>
          <span><span className={css.rankBar} style={{ width: `${((r.value ?? 0) / top) * 100}%` }} /></span>
          <span>{r.value}</span>
        </div>
      ))}
      {!!props.first && props.rows.length > first && <Button variant="plain" onClick={() => setAll(!all)}>{t(all ? 'action.showLess' : 'action.showAll')}</Button>}
      <DataTable title={props.title} rows={props.rows} />
    </Frame>
  );
}

export function Insights() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const symptomName = useSymptomName();
  const short = (d: string) => formatDate(d, lang, { day: 'numeric', month: 'short' });
  const pregnant = profile.stage === 'pregnant';
  const has = (rows: Row[]) => rows.some((r) => r.value || r.open);

  const sizes = lengths(data, profile);
  const lengthRows = (list: { date: string; value: number }[]): Row[] =>
    list.map((x) => ({ label: short(x.date), value: x.value, text: t('insight.days', { n: x.value }) }));
  const meanOf = (list: { value: number }[]) => average(list.map((x) => x.value));

  const dayRows = (read: 'pain' | 'flow'): Row[] =>
    byCycleDay(data, profile, today, read).map((d) => ({
      label: t('insight.day', { n: d.day }),
      value: d.value,
      text: d.value === undefined ? t('insight.blank') : t(read === 'pain' ? 'insight.painValue' : 'insight.flowValue', { value: d.value, n: d.count }),
    }));
  const peak = (rows: Row[]) => rows.reduce((a, b) => ((b.value ?? 0) > (a.value ?? 0) ? b : a), rows[0]);
  const pain = dayRows('pain');
  const flow = dayRows('flow');

  const counted = (label: (id: string) => string, list: { id: string; value: number }[]): Row[] =>
    list.map((x) => ({ label: label(x.id), value: x.value, text: t('insight.days', { n: x.value }) }));
  const moods = counted((id) => t(`mood.${id as MoodId}`), frequency(data, profile, today, 'moods'));
  const symptoms = counted(symptomName, frequency(data, profile, today, 'symptoms'));
  const energies = counted((id) => t(`energy.${id as '1' | '2' | '3'}`), energy(data, profile, today));
  const most = (rows: Row[]) => (rows.length ? t('insight.most', { name: rows[0].label, n: rows[0].value! }) : undefined);

  const nights = sleep(data, profile, today);
  const slept = nights.flatMap((n) => (n.value === undefined ? [] : [n.value]));
  const habit = habits(data, profile, today);
  const taken = habit.reduce((a, d) => a + d.taken, 0);
  const skipped = habit.reduce((a, d) => a + d.skipped, 0);
  const listed = habit.reduce((a, d) => a + d.list, 0);

  const content = visibleContent(profile, today);
  const signs = content.mode === 'adult' || content.mode === 'teen' ? content.signs : null;
  const weeks = signs ? summary(data, profile.id, today) : [];
  const signRows: Row[] = (signs ?? [])
    .map((s) => {
      const n = weeks.filter((w) => (w.checkIn?.signs[s] ?? 0) > 0).length;
      return { label: t(`signs.${s}` as Key), value: n, text: t('insight.weeks', { n }) };
    })
    .sort((a, b) => b.value - a.value);
  const minutes: Row[] = weeks.map((w) => ({ label: short(w.start), value: w.movement, text: t('insight.minutes', { n: w.movement ?? 0 }) }));

  const progress = pregnant && profile.pregnancy ? pregnancyProgress(profile.pregnancy, today) : null;
  const since = addDays(today, -29);
  const noted = new Set([
    ...data.logs.filter((l) => l.profileId === profile.id && l.date >= since && l.date <= today).map((l) => l.date),
    ...data.ticks.filter((x) => x.profileId === profile.id && x.date >= since && x.date <= today).map((x) => x.date),
  ]).size;
  const tiles: [string, string][] = [];
  if (!pregnant && sizes.cycle.length) tiles.push([t('insight.avgCycle'), t('insight.days', { n: meanOf(sizes.cycle)! })]);
  if (!pregnant && sizes.period.length) tiles.push([t('insight.avgPeriod'), t('insight.days', { n: meanOf(sizes.period)! })]);
  if (progress?.valid) tiles.push([t('insight.week'), String(progress.week)]);
  tiles.push([t('insight.noted'), `${noted}/30`]);

  return (
    <div data-testid="insights">
      <section className={css.section}>
        <h2 className="heading">{t('insight.title')}</h2>
        <dl className={css.tiles}>
          {tiles.map(([label, value]) => <div key={label}><dt>{label}</dt><dd>{value}</dd></div>)}
        </dl>
      </section>
      {progress?.valid && (
        <Frame id="pregnancy" title={t('insight.pregnancy')} reading={t('insight.pregReading', { week: progress.week, left: Math.max(0, 40 - progress.week) })} empty="">
          <div className={css.progress} role="img" aria-label={t('insight.pregnancy')}>
            {Array.from({ length: 40 }, (_, i) => <span key={i} className={i < progress.week ? css.past : undefined} />)}
          </div>
        </Frame>
      )}
      {!pregnant && (
        <>
          <Columns id="cycle" title={t('insight.cycle')} rows={lengthRows(sizes.cycle)} mean={meanOf(sizes.cycle)}
            reading={sizes.cycle.length ? t('insight.cycleReading', { n: meanOf(sizes.cycle)!, count: sizes.cycle.length }) : undefined}
            empty={t('insight.cycleEmpty')} />
          <Columns id="period" title={t('insight.period')} rows={lengthRows(sizes.period)} mean={meanOf(sizes.period)}
            reading={sizes.period.length ? t('insight.periodReading', { n: meanOf(sizes.period)!, count: sizes.period.length }) : undefined}
            empty={t('insight.periodEmpty')} />
          <Columns id="pain" title={t('insight.pain')} rows={pain} max={3}
            reading={has(pain) ? t('insight.painReading', { day: peak(pain).label }) : pain.some((r) => r.value === 0) ? t('insight.noPain') : undefined}
            empty={t('insight.painEmpty')} />
          <Columns id="flow" title={t('insight.flow')} rows={flow} max={4}
            reading={has(flow) ? t('insight.flowReading', { day: peak(flow).label }) : undefined}
            empty={t('insight.flowEmpty')} />
        </>
      )}
      <Ranked id="moods" title={t('insight.moods')} rows={moods} reading={most(moods)} empty={t('insight.moodEmpty')} />
      <Ranked id="symptoms" first={8} title={t('insight.symptoms')} rows={symptoms} reading={most(symptoms)} empty={t('insight.symptomEmpty')} />
      <Ranked id="energy" title={t('insight.energy')} rows={energies} reading={most(energies)} empty={t('insight.energyEmpty')} />
      <Columns id="sleep" title={t('insight.sleep')} mean={average(slept)}
        rows={nights.map((n) => ({ label: short(n.date), value: n.value, text: n.value === undefined ? t('insight.blank') : t('insight.hours', { n: n.value }) }))}
        reading={slept.length ? t('insight.sleepReading', { n: average(slept)!, count: slept.length }) : undefined}
        empty={t('insight.sleepEmpty')} />
      <Columns id="medicines" title={t('insight.medicines')}
        rows={habit.map((d) => ({ label: short(d.date), value: d.taken, open: d.skipped, text: t('insight.doseValue', { taken: d.taken, skipped: d.skipped }) }))}
        reading={taken + skipped ? t('insight.doseReading', { taken, skipped }) : undefined}
        empty={t('insight.doseEmpty')} />
      <Columns id="list" title={t('insight.list')}
        rows={habit.map((d) => ({ label: short(d.date), value: d.list, text: String(d.list) }))}
        reading={listed ? t('insight.listReading', { n: listed }) : undefined}
        empty={t('insight.listEmpty')} />
      {signs && (
        <>
          <Ranked id="signs" title={t('insight.signs')} rows={signRows}
            reading={signRows.some((r) => r.value) ? t('insight.signsReading', { name: signRows[0].label, n: signRows[0].value! }) : undefined}
            empty={t('insight.signsEmpty')} />
          <Columns id="activity" title={t('insight.activity')} rows={minutes}
            reading={has(minutes) ? t('insight.activityReading', { n: minutes.at(-1)!.value ?? 0 }) : undefined}
            empty={t('insight.activityEmpty')} />
        </>
      )}
      <p className={cx('small', css.muted)}>{t('insight.note')}</p>
    </div>
  );
}
