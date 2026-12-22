'use client';

/* Today's pregnancy chance, and the words that must go with any daily level. */
import Link from 'next/link';
import { Strings, useI18n } from '@/i18n';
import { chance, METHOD_REASONS, type Chance, type DayLevel, type NoChance } from '@/lib/cycle/chance';
import { formatDate } from '@/lib/dates';
import { useApp } from './AppShell';
import css from './app.module.css';
import { cx } from './ui';

/** Nothing at all in discreet mode. */
export function useChance(): Chance | null {
  const { data, profile, prefs, today } = useApp();
  return prefs.discreet ? null : chance(data.periods.filter((p) => p.profileId === profile.id), profile, today, data.logs);
}

/** A level in words. Without counting her method, it is never called a chance of pregnancy. */
export const levelKey = (value: Chance | null, level: DayLevel) =>
  value?.show && value.cycleOnly && level !== 'period' ? (`contra.cycle.${level}` as const) : (`chance.${level}` as const);

function Reason({ reason }: { reason: NoChance }) {
  const { t } = useI18n();
  return <p className={cx('small', css.muted)} data-testid="chance">{t(`chance.no.${reason}`)}</p>;
}

/** Why there is no level; the later reasons bring their words with them. */
export function NoLevel({ reason }: { reason: NoChance }) {
  return (METHOD_REASONS as readonly string[]).includes(reason)
    ? <Strings need={['contra']}><Reason reason={reason} /></Strings>
    : <Reason reason={reason} />;
}

export function ChanceNotes({ value }: { value: Extract<Chance, { show: true }> }) {
  const { profile } = useApp();
  const { t } = useI18n();
  return (
    <>
      {value.rough && <p className="small">{t('chance.rough', { n: value.m })}</p>}
      {value.rough && !profile.typicalCycle && (
        <p className="small"><Link href="/settings/#cycle">{t('chance.enter')}</Link></p>
      )}
      <p className={cx('small', css.muted)} data-testid="chance-caution">{t('chance.caution')}</p>
    </>
  );
}

export function TodayChance() {
  const { today, profile } = useApp();
  const { t, lang } = useI18n();
  const value = useChance();
  if (!value) return null;
  // The method's own card says what stands in place of the level.
  if (!value.show) return value.reason === 'method' && profile.contra?.show ? null : <NoLevel reason={value.reason} />;
  const level = value.on(today)!;
  return (
    <div className={css.chanceBox} data-testid="chance">
      {value.cycleOnly && <p className="small">{t('contra.cycleTitle')}</p>}
      <p><strong>
        <span className={cx(css.levelMark, css[`level-${level}`])} aria-hidden>{t(`chance.mark.${level}`)}</span>{' '}
        {t('chance.today', { level: t(levelKey(value, level)) })}
      </strong></p>
      <p>{t('chance.date', { date: formatDate(value.ovulation, lang) })}</p>
      <ChanceNotes value={value} />
    </div>
  );
}
