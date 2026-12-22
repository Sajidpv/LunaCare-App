'use client';

/* The signature element: one woven row per cycle, aligned at day 1. */
import { useEffect, useState } from 'react';
import { useI18n } from '@/i18n';
import { drawnEndDay, periodsSinceRestart } from '@/lib/cycle/common';
import { estimate, forecast } from '@/lib/cycle/estimate';
import { diffDays, formatDate, toDay } from '@/lib/dates';
import { nextWords } from '@/lib/nextText';
import type { Period } from '@/lib/types';
import { useApp } from './AppShell';
import css from './app.module.css';
import { cx } from './ui';

// Once per cold open.
let woven = false;

interface RowData {
  period: Period;
  bleed: number; // bleeding days from day 1
  length?: number; // completed cycles only
  today?: number; // 0-based column
  expected?: [number, number]; // likely period days
  possible?: [number, number]; // where it could start
}

function Strands({ row, cols }: { row: RowData; cols: number }) {
  const length = Math.min(cols, row.length ?? cols);
  return (
    <svg viewBox={`0 0 ${cols * 10} 24`} preserveAspectRatio="none" aria-hidden>
      {Array.from({ length }, (_, i) => {
        if (i < row.bleed) return <rect key={i} className={css.bled} x={i * 10 + 0.8} y={2} width={8.4} height={20} rx={4.2} ry={6} />;
        if (row.expected && i >= row.expected[0] && i <= row.expected[1]) {
          return <rect key={i} className={css.expected} x={i * 10 + 1.5} y={3} width={7} height={18} rx={3.5} ry={6} />;
        }
        if (row.possible && i >= row.possible[0] && i <= row.possible[1]) {
          return <rect key={i} className={css.possible} x={i * 10 + 1.5} y={7} width={7} height={10} rx={3.5} ry={5} />;
        }
        // A zero-length round-capped line stays a round bead however the row is stretched.
        const y = i % 2 ? 10 : 14;
        return <line key={i} className={css.strand} x1={i * 10 + 5} x2={i * 10 + 5.01} y1={y} y2={y} vectorEffect="non-scaling-stroke" />;
      })}
      {row.today !== undefined && row.today < cols && (
        <line className={css.post} x1={row.today * 10 + 5} x2={row.today * 10 + 5} y1={0} y2={24} vectorEffect="non-scaling-stroke" />
      )}
    </svg>
  );
}

export function Weave(props: { cycles: number; onSelect?: (period: Period) => void }) {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const [animate] = useState(() => !woven);
  useEffect(() => {
    woven = true;
  }, []);

  const mine = data.periods.filter((p) => p.profileId === profile.id);
  const periods = periodsSinceRestart(mine, profile);
  if (!periods.length) return null;

  const est = estimate(mine, profile);
  const window = forecast(est, today)?.windows[0];
  const rows: RowData[] = periods.map((period, i) => {
    const next = periods[i + 1];
    const end = drawnEndDay(period, est.p, today);
    const row: RowData = { period, bleed: end - toDay(period.start) + 1 };
    if (next) row.length = diffDays(next.start, period.start);
    else {
      row.today = diffDays(today, period.start);
      if (window) {
        const likely = diffDays(window.center, period.start);
        row.expected = [likely, likely + est.p - 1];
        row.possible = [diffDays(window.from, period.start), diffDays(window.to, period.start)];
      }
    }
    return row;
  });
  const shown = rows.slice(-(props.cycles + 1));
  const current = shown[shown.length - 1];
  const longest = Math.max(
    ...shown.map((r) => r.length ?? Math.max(r.bleed, (r.today ?? 0) + 1, r.expected ? Math.max(r.expected[1], r.possible![1]) + 1 : 0)),
  );
  const cols = Math.min(45, Math.max(28, longest));

  const done = shown.flatMap((r) => (r.length ? [r.length] : []));
  const sentences = [
    done.length ? t('weave.label.lengths', { lengths: done.join(', ') }) : '',
    t('weave.label.day', { day: (current.today ?? 0) + 1 }),
    window ? t('weave.label.expected', nextWords(window, lang)) : '',
  ].filter(Boolean).join(' ');

  const note = (r: RowData) => (r.length ? String(r.length) : t('weave.day', { n: (r.today ?? 0) + 1 }));

  if (!props.onSelect) {
    return (
      <div className={css.weave} role="img" aria-label={sentences}>
        {shown.map((row) => (
          <div key={row.period.id} className={cx(css.weaveRow, animate && !row.length && css.weaveIn)}>
            <Strands row={row} cols={cols} />
            <span className={css.weaveNote}>{note(row)}</span>
          </div>
        ))}
      </div>
    );
  }
  return (
    <div className={css.weave}>
      {shown.map((row) => (
        <button
          type="button"
          key={row.period.id}
          className={css.weaveRow}
          onClick={() => props.onSelect!(row.period)}
          // The name starts with the text shown on the row, for people who use voice control.
          aria-label={`${note(row)}. ${
            row.length
              ? t('weave.edit', { date: formatDate(row.period.start, lang), n: row.length })
              : t('weave.editCurrent', { date: formatDate(row.period.start, lang) })
          }`}
        >
          <Strands row={row} cols={cols} />
          <span className={css.weaveNote}>{note(row)}</span>
        </button>
      ))}
    </div>
  );
}
