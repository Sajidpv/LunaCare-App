'use client';

/* What the doctor rules found in her own notes. Never a diagnosis, never "all is well". */
import { CircleAlert, CircleCheck, CircleHelp, Phone, Stethoscope } from 'lucide-react';
import { Strings, useI18n } from '@/i18n';
import { formatDate } from '@/lib/dates';
import { checkedRules, health } from '@/lib/health';
import { useApp } from './AppShell';
import css from './app.module.css';
import { cx } from './ui';

export const HEALTH_ICONS = { unknown: CircleHelp, clear: CircleCheck, mention: Stethoscope, soon: CircleAlert, now: Phone };

export function Health() {
  const { profile } = useApp();
  return profile.contra ? <Strings need={['contra']}><Card /></Strings> : <Card />;
}

function Card() {
  const { data, prefs, profile, today } = useApp();
  const { t, lang } = useI18n();
  const { level, reasons } = health(data, profile, today);
  // Discreet mode shows the card only when there is something to act on.
  if (prefs.discreet && (level === 'unknown' || level === 'clear')) return null;
  const Icon = HEALTH_ICONS[level];
  const date = (d: string) => formatDate(d, lang, { day: 'numeric', month: 'short', year: 'numeric' });
  return (
    <section
      className={cx(css.section, css.panel, css.health, (level === 'soon' || level === 'now') && css.warnPanel)}
      aria-label={t('health.title')}
      data-testid="health"
      data-level={level}
    >
      <details>
        <summary>
          <Icon size={24} strokeWidth={1.75} aria-hidden />
          <span className={css.grow}>
            {t(`health.${level}`)}
            <span className={css.sub}>{t('health.why')}</span>
          </span>
        </summary>
        {level === 'unknown' && <p>{t(profile.stage === 'pregnant' ? 'health.addPreg' : 'health.add')}</p>}
        {reasons.map((r) => (
          <div key={r.id}>
            <h3>{t(`rule.${r.id}`)}</h3>
            {r.range && <p>{t('health.range', { min: r.range[0], max: r.range[1] })}</p>}
            {!!r.dates.length && <p>{t('health.entries', { dates: r.dates.map(date).join(', ') })}</p>}
          </div>
        ))}
        <h3>{t('health.checked')}</h3>
        <ul>
          {checkedRules(profile).map((id) => <li key={id}>{t(`rule.${id}`)}</li>)}
        </ul>
        {profile.hormonal && <p>{t('health.hormonal')}</p>}
      </details>
      <p className="small">{t('health.disclaimer')}</p>
    </section>
  );
}
