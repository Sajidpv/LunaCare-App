'use client';

/* Strength A, with a line drawing per move. */
import { useI18n } from '@/i18n';
import css from './app.module.css';

const MOVES = [
  // sit to stand
  'M10 34H30V64M30 34V8M10 34V64M46 14a6 6 0 1 0 .1 0M46 27L40 44L54 48V64',
  // wall push-up
  'M62 6V66M24 18a6 6 0 1 0 .1 0M28 30L40 46L28 66M31 34L48 32L62 30',
  // glute bridge
  'M4 60H68M13 46a6 6 0 1 0 .1 0M20 56L40 36L54 38L56 60',
  // backpack row
  'M16 18a6 6 0 1 0 .1 0M22 30L48 36L46 64M26 31L30 46M24 46H36V58H24ZM60 36V64M50 36H68',
  // heel raise
  'M36 8a6 6 0 1 0 .1 0M36 20V42L32 60L38 60M36 26L58 30M60 8V66',
];

export function Moves() {
  const { t } = useI18n();
  return (
    <>
      <ol className={css.moves}>
        {([1, 2, 3, 4, 5] as const).map((n) => (
          <li key={n}>
            <svg viewBox="0 0 72 72" aria-hidden><path d={MOVES[n - 1]} /></svg>
            <div>
              <h3 className="heading">{t(`move.m${n}`)}</h3>
              <p>{t(`move.m${n}how`)}</p>
            </div>
          </li>
        ))}
      </ol>
      <p>{t('move.between')}</p>
    </>
  );
}
