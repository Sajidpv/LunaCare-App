'use client';

/* Who a profile is for, and the optional birth month and year. */
import { useI18n } from '@/i18n';
import { formatDate } from '@/lib/dates';
import { RELATIONS, type Relation } from '@/lib/types';
import css from './app.module.css';
import { Choice, Select } from './ui';

export interface Who {
  relation?: Relation;
  birthYear?: number;
  birthMonth?: number;
  birthDay?: number;
}

export const monthOptions = (lang: 'en' | 'ml', empty: string) => [
  ['', empty] as const,
  ...Array.from({ length: 12 }, (_, i) =>
    [String(i + 1), formatDate(`2000-${String(i + 1).padStart(2, '0')}-01`, lang, { month: 'long' })] as const),
];

export const yearOptions = (from: number, to: number, empty: string) => [
  ['', empty] as const,
  ...Array.from({ length: to - from + 1 }, (_, i) => [String(to - i), String(to - i)] as const),
];

export function FamilyFields({ value, today, onChange }: { value: Who; today: string; onChange: (next: Who) => void }) {
  const { t, lang } = useI18n();
  const year = Number(today.slice(0, 4));
  const number = (v: string) => (v ? Number(v) : undefined);
  return (
    <>
      <Choice label={t('family.relation')} clearable value={value.relation} onChange={(relation) => onChange({ ...value, relation })}
        options={RELATIONS.map((r) => [r, t(`family.rel.${r}`)] as const)} />
      <div className={css.pair}>
        <Select label={t('family.birthDay')} value={String(value.birthDay ?? '')}
          options={[['', t('family.skip')], ...Array.from({ length: 31 }, (_, i) => [String(i + 1), String(i + 1)] as const)]}
          onChange={(v) => onChange({ ...value, birthDay: number(v) })} />
        <Select label={t('family.birthMonth')} value={String(value.birthMonth ?? '')}
          options={monthOptions(lang, t('family.skip'))} onChange={(v) => onChange({ ...value, birthMonth: number(v) })} />
        <Select label={t('family.birthYear')} value={String(value.birthYear ?? '')}
          options={yearOptions(year - 100, year, t('family.skip'))} onChange={(v) => onChange({ ...value, birthYear: number(v) })} />
      </div>
    </>
  );
}

/** A profile with these fields set, and the empty ones removed. */
export function withWho<T extends Who>(profile: T, who: Who): T {
  const next = { ...profile, ...who };
  for (const key of ['relation', 'birthYear', 'birthMonth', 'birthDay'] as const) if (next[key] === undefined) delete next[key];
  return next;
}
