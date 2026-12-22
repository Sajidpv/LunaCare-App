'use client';

/*
 * Waking temperatures and mucus notes as written. No cover line, ovulation mark, smoothing
 * or remark on a rise (SPEC-EXTRA §4).
 */
import { Strings, useI18n } from '@/i18n';
import { isPeriodDay } from '@/lib/daily';
import { addDays, formatDate } from '@/lib/dates';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { cx } from '../ui';

const DAYS = 40;

function View() {
  const { data, profile, prefs, today } = useApp();
  const { t, lang } = useI18n();
  const short = (d: string) => formatDate(d, lang, { day: 'numeric', month: 'short' });
  const days = Array.from({ length: DAYS }, (_, i) => addDays(today, i + 1 - DAYS)).map((date) => {
    const log = data.logs.find((l) => l.profileId === profile.id && l.date === date);
    const c = profile.bodyNotes?.basal && log?.basal ? log.tempC : undefined;
    return {
      date,
      temp: c === undefined ? undefined : prefs.tempUnit === 'F' ? Math.round((c * 9 / 5 + 32) * 100) / 100 : c,
      mucus: profile.bodyNotes?.mucus ? log?.mucus : undefined,
      period: isPeriodDay(data, profile, date, today),
    };
  });
  const noted = days.filter((d) => d.temp !== undefined || d.mucus);
  if (!noted.length) return null;
  const temps = days.flatMap((d) => (d.temp === undefined ? [] : [d.temp]));
  const [low, high] = [Math.min(...temps) - 0.2, Math.max(...temps) + 0.2];
  const y = (v: number) => 95 - ((v - low) / (high - low)) * 90;
  const value = (d: (typeof days)[number]) => [
    d.temp === undefined ? '' : `${d.temp.toFixed(2)} °${prefs.tempUnit}`,
    d.mucus ? t(`mucus.${d.mucus}`) : '',
    d.period ? t('body.periodDay') : '',
  ].filter(Boolean).join(', ');
  return (
    <section className={cx(css.section, css.panel)} data-testid="basal">
      <h2 className="heading">{t('body.chart')}</h2>
      <p><strong>{t('body.caution')}</strong></p>
      {!!temps.length && (
        <svg className={css.columnsChart} viewBox={`0 0 ${DAYS * 10} 100`} preserveAspectRatio="none" role="img" aria-label={t('body.chart')}>
          {days.map((d, i) => d.period && <rect key={d.date} className={css.shade} x={i * 10} y={0} width={10} height={100} />)}
          {days.map((d, i) => {
            if (d.temp === undefined) return null;
            const next = days[i + 1]?.temp;
            // Gaps are left open: only neighbouring days are joined.
            return (
              <g key={d.date}>
                {next !== undefined && <line className={css.mean} x1={i * 10 + 5} y1={y(d.temp)} x2={i * 10 + 15} y2={y(next)} />}
                <rect x={i * 10 + 2} y={y(d.temp) - 2} width={6} height={4} rx={2} />
              </g>
            );
          })}
        </svg>
      )}
      <div className={css.ends} aria-hidden><span>{short(days[0].date)}</span><span>{short(today)}</span></div>
      {noted.some((d) => d.mucus) && (
        <p className="small">{noted.filter((d) => d.mucus).slice(-8).map((d) => `${short(d.date)}: ${t(`mucus.${d.mucus!}`)}`).join(' · ')}</p>
      )}
      <details className={css.details}>
        <summary className="small">{t('cycles.table')}</summary>
        <table className={css.table}>
          <tbody>{noted.map((d) => <tr key={d.date}><th scope="row">{short(d.date)}</th><td>{value(d)}</td></tr>)}</tbody>
        </table>
      </details>
      <p className="small">{t('body.how')}</p>
      <p className="small">{t('body.discharge')}</p>
    </section>
  );
}

export const Basal = () => <Strings need={['mode', 'pages']}><View /></Strings>;
