'use client';

import { useState } from 'react';
import { useI18n } from '@/i18n';
import { formatDate, toDay } from '@/lib/dates';
import type { ISODate } from '@/lib/types';
import css from './app.module.css';
import { Button } from './ui';

export interface Point {
  date: ISODate;
  value: number;
}

/** One series. Readings more than `gap` days apart are not joined. No trend words or norms. */
export function LineChart({ name, points, gap }: { name: string; points: Point[]; gap: number }) {
  const { t, lang } = useI18n();
  const [table, setTable] = useState(false);
  if (!points.length) return null;
  // Converted readings can carry long float tails.
  const values = points.map((p) => Math.round(p.value * 100) / 100);
  const [min, max] = [Math.min(...values), Math.max(...values)];
  const [from, to] = [toDay(points[0].date), toDay(points[points.length - 1].date)];
  const x = (d: ISODate) => (to === from ? 180 : 44 + ((toDay(d) - from) / (to - from)) * 268);
  const y = (v: number) => (max === min ? 60 : 100 - ((v - min) / (max - min)) * 80);
  const path = points
    .map((p, i) => `${i && toDay(p.date) - toDay(points[i - 1].date) <= gap ? 'L' : 'M'}${x(p.date)} ${y(p.value)}`)
    .join(' ');
  const short = (d: ISODate) => formatDate(d, lang, { day: 'numeric', month: 'short' });

  return (
    <section className={css.section}>
      <div className={css.headRow}>
        <h2 className="heading">{name}</h2>
        <Button variant="plain" onClick={() => setTable(!table)}>{t(table ? 'cycles.chart' : 'cycles.table')}</Button>
      </div>
      {table ? (
        <table className={css.table}>
          <thead>
            <tr><th scope="col">{t('cycles.date')}</th><th scope="col">{t('cycles.value')}</th></tr>
          </thead>
          <tbody>
            {points.map((p) => (
              <tr key={p.date}><th scope="row">{formatDate(p.date, lang)}</th><td>{Math.round(p.value * 100) / 100}</td></tr>
            ))}
          </tbody>
        </table>
      ) : (
        <svg className={css.chart} viewBox="0 0 320 132" role="img"
          aria-label={t('cycles.chartLabel', { name, count: points.length, min, max })}>
          {(max === min ? [max] : [max, min]).map((v) => (
            <g key={v}>
              <line x1={44} x2={312} y1={y(v)} y2={y(v)} />
              <text x={0} y={y(v) + 4}>{v}</text>
            </g>
          ))}
          <path d={path} />
          {points.map((p) => <circle key={p.date} cx={x(p.date)} cy={y(p.value)} r={3} />)}
          <text x={44} y={126}>{short(points[0].date)}</text>
          {to !== from && <text x={312} y={126} textAnchor="end">{short(points[points.length - 1].date)}</text>}
        </svg>
      )}
    </section>
  );
}
