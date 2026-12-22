'use client';

/* The pregnancy date fields, shared by onboarding, profiles and Today. */
import { useI18n } from '@/i18n';
import { addDays } from '@/lib/dates';
import { Choice, DateField } from './ui';
export type Basis = 'lmp' | 'dueDate';

export const pregnancyRange = (basis: Basis, today: string) =>
  basis === 'lmp' ? { min: addDays(today, -301), max: today } : { min: addDays(today, -21), max: addDays(today, 280) };

export function PregnancyDates(props: {
  basis: Basis;
  date: string;
  today: string;
  onChange: (basis: Basis, date: string) => void;
}) {
  const { t } = useI18n();
  return (
    <>
      <Choice
        label={t('preg.basis')}
        value={props.basis}
        onChange={(v) => v && props.onChange(v, '')}
        options={[['lmp', t('preg.lmp')], ['dueDate', t('preg.dueDate')]]}
      />
      <DateField
        label={t(props.basis === 'lmp' ? 'preg.lmp' : 'preg.dueDate')}
        value={props.date}
        {...pregnancyRange(props.basis, props.today)}
        onChange={(date) => props.onChange(props.basis, date)}
      />
    </>
  );
}

