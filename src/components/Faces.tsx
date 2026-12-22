/* Our own little faces for pain and mood chips. The word is always beside them. */
import type { Key } from '@/i18n';
import { MOODS, type MoodId } from '@/lib/types';
import css from './app.module.css';

const EYES = 'M9 10v.5M15 10v.5';
const SHUT = 'M7.5 10.5h3M13.5 10.5h3';
const PAIN = [
  `${EYES}M8 14.5q4 3.5 8 0`,
  `${EYES}M8.5 15.5h7`,
  `${EYES}M8 16.5q4-3.5 8 0`,
  `${SHUT}M8 17q4-5 8 0z`,
];
const MOOD: Record<MoodId, string> = {
  calm: `${SHUT}M9 15q3 2 6 0`,
  happy: `${EYES}M7.5 14q4.5 6 9 0z`,
  low: `${EYES}M9 16.5q3-2.5 6 0`,
  irritable: `M7.5 8l3 1.5M16.5 8l-3 1.5M9 11v.5M15 11v.5M9 16h6`,
  anxious: `${EYES}M8 16q1.3-2 2.7 0t2.6 0t2.7 0`,
  tired: `${SHUT}M12 17a1.5 1.8 0 1 0 0-3.6a1.5 1.8 0 1 0 0 3.6z`,
};

function Option({ d, text }: { d: string; text: string }) {
  return (
    <span className={css.faceOption}>
      <svg width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" aria-hidden>
        <circle cx="12" cy="12" r="10.5" />
        <path d={d} />
      </svg>
      {text}
    </span>
  );
}

type T = (key: Key) => string;
export const painOptions = (t: T) => ([0, 1, 2, 3] as const).map((p) => [p, <Option key={p} d={PAIN[p]} text={t(`pain.${p}`)} />] as const);
export const moodOptions = (t: T) => MOODS.map((m) => [m, <Option key={m} d={MOOD[m]} text={t(`mood.${m}`)} />] as const);
export const energyOptions = (t: T) => ([1, 2, 3] as const).map((e) => [e, t(`energy.${e}`)] as const);
