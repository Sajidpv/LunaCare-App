'use client';

/*
 * Where today falls in the current estimate, and nothing more: no ring without an estimate,
 * and when late it is full and says by how much.
 */
import { useI18n } from '@/i18n';
import { periodsSinceRestart } from '@/lib/cycle/common';
import { estimate } from '@/lib/cycle/estimate';
import type { Status } from '@/lib/cycle/status';
import { diffDays } from '@/lib/dates';
import { useApp } from './AppShell';
import css from './app.module.css';

const R = 52;
const AROUND = 2 * Math.PI * R;

export function Ring({ state }: { state: Status }) {
  const { data, profile, today } = useApp();
  const { t } = useI18n();
  const mine = data.periods.filter((p) => p.profileId === profile.id);
  const last = periodsSinceRestart(mine, profile).at(-1);
  if (!last || state.kind === 'lapsed' || state.kind === 'pregnant' || state.kind === 'none' || state.kind === 'break' || state.kind === 'noDates') return null;
  const est = estimate(mine, profile);
  const day = diffDays(today, last.start) + 1;
  const late = state.kind === 'late' ? state.days : 0;
  const bled = Math.min(day, last.end ? diffDays(last.end, last.start) + 1 : Math.min(day, est.p));
  /** An arc from day `from` (0-based) covering `days`. */
  const arc = (from: number, days: number) => ({
    strokeDasharray: `${(Math.min(days, est.m - from) / est.m) * AROUND} ${AROUND}`,
    strokeDashoffset: -(from / est.m) * AROUND,
  });
  const rough = est.confidence !== 'steady';

  return (
    <div className={css.ring} role="img" data-testid="ring"
      aria-label={[t('ring.label', { day, n: est.m }), late ? t('ring.late', { n: late }) : '', rough ? t('ring.rough') : ''].filter(Boolean).join(' ')}>
      <svg viewBox="0 0 120 120" aria-hidden>
        <circle className={css.ringTrack} cx="60" cy="60" r={R} />
        <circle className={css.ringDone} cx="60" cy="60" r={R} style={arc(0, Math.min(day, est.m))} />
        <circle className={css.ringBled} cx="60" cy="60" r={R} style={arc(0, bled)} />
      </svg>
      <div className={css.ringMiddle} aria-hidden>
        {t('ring.day')}
        <strong>{day}</strong>
        {late ? t('ring.late', { n: late }) : t('ring.of', { n: est.m })}
        {rough && <span>{t('ring.rough')}</span>}
      </div>
    </div>
  );
}
