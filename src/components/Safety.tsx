'use client';

/* Goes on every view that shows an estimate. */
import { useI18n } from '@/i18n';
import { isMinor } from '@/lib/age';
import { useApp } from './AppShell';
import css from './app.module.css';
import { cx } from './ui';

export function useSafety(): string {
  const { profile, today } = useApp();
  const { t } = useI18n();
  if (profile.stage === 'pregnant') return t('estimate.safetyPreg');
  return t(profile.stage === 'firstPeriods' || isMinor(profile, today) ? 'estimate.safetyYoung' : 'estimate.safety');
}

export function Safety({ text }: { text?: string }) {
  const own = useSafety();
  return <p className={cx('small', css.muted)} data-testid="safety">{text ?? own}</p>;
}
