'use client';

/* Changes on each day of a period, one chart per product. Products are never compared. */
import { Strings, useI18n } from '@/i18n';
import { byStart, drawnEndDay } from '@/lib/cycle/common';
import { periodLength } from '@/lib/cycle/estimate';
import { addDays, toDay } from '@/lib/dates';
import { changes } from '@/lib/products';
import { PRODUCTS } from '@/lib/types';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { cx } from '../ui';

const DAYS = 8;

function Charts() {
  const { data, profile, today } = useApp();
  const { t } = useI18n();
  const periods = byStart(data.periods.filter((p) => p.profileId === profile.id && p.start <= today));
  const length = periodLength(periods, profile);
  const mine = changes(data, profile.id).filter((c) => c.product && !c.out);
  return (
    <>
      {PRODUCTS.map((product) => {
        const ticks = mine.filter((c) => c.product === product);
        const days = periods.map((p) => Array.from({ length: Math.min(DAYS, drawnEndDay(p, length, today) - toDay(p.start) + 1) },
          (_, i) => ticks.filter((c) => c.date === addDays(p.start, i)).length));
        // Only periods in which this product was logged count.
        const used = days.filter((d) => d.some(Boolean));
        if (used.length < 2) return null;
        const rows = Array.from({ length: DAYS }, (_, i) => {
          const values = used.flatMap((d) => (i < d.length ? [d[i]] : []));
          return values.length ? Math.round((values.reduce((a, b) => a + b, 0) / values.length) * 10) / 10 : 0;
        });
        const top = Math.max(1, ...rows);
        const title = t('prod.chart', { name: t(`prod.${product}`) });
        return (
          <section key={product} className={cx(css.section, css.panel)} data-chart={`changes-${product}`}>
            <h3 className="heading">{title}</h3>
            <p className={css.muted}>{t('prod.chartNote')}</p>
            <svg className={css.columnsChart} viewBox={`0 0 ${DAYS * 10} 100`} preserveAspectRatio="none" role="img" aria-label={title}>
              {rows.map((v, i) => !!v && <rect key={i} x={i * 10 + 1.5} y={100 - (v / top) * 92} width={7} height={(v / top) * 92} rx={1} />)}
              <line x1={0} x2={DAYS * 10} y1={100} y2={100} />
            </svg>
            <details className={css.details}>
              <summary className="small">{t('cycles.table')}</summary>
              <table className={css.table}>
                <tbody>
                  {rows.map((v, i) => <tr key={i}><th scope="row">{t('prod.day', { n: i + 1 })}</th><td>{t('prod.times', { n: v })}</td></tr>)}
                </tbody>
              </table>
            </details>
          </section>
        );
      })}
    </>
  );
}

export const ProductChart = () => <Strings need={['prod', 'pages']}><Charts /></Strings>;
