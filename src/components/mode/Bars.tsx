'use client';

import { useI18n } from '@/i18n';
import css from '../app.module.css';

/** One series: bars, and the same numbers as a table. */
export function Bars({ title, rows }: { title: string; rows: { label: string; value: number; text: string }[] }) {
  const { t } = useI18n();
  const top = Math.max(1, ...rows.map((r) => r.value));
  return (
    <>
      <h3 className="heading">{title}</h3>
      <svg className={css.columnsChart} viewBox={`0 0 ${Math.max(rows.length, 6) * 10} 100`} preserveAspectRatio="none" role="img" aria-label={title}>
        {rows.map((r, i) => !!r.value && <rect key={i} x={i * 10 + 1.5} y={100 - (r.value / top) * 92} width={7} height={(r.value / top) * 92} rx={1} />)}
        <line x1={0} x2={Math.max(rows.length, 6) * 10} y1={100} y2={100} />
      </svg>
      <details className={css.details}>
        <summary className="small">{t('cycles.table')}</summary>
        <table className={css.table}>
          <caption className={css.sr}>{title}</caption>
          <tbody>{rows.map((r, i) => <tr key={i}><th scope="row">{r.label}</th><td>{r.text}</td></tr>)}</tbody>
        </table>
      </details>
    </>
  );
}
