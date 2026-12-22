'use client';

/* What can still be done after unprotected sex. No dose, brand or price. */
import { useI18n } from '@/i18n';
import { ecStep, type AfterSex } from '@/lib/contra';
import { diffDays, formatDate } from '@/lib/dates';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { cx, Sheet } from '../ui';

export function Worried({ after, onClose }: { after?: AfterSex; onClose: () => void }) {
  const { today } = useApp();
  const { t, lang } = useI18n();
  const found = after?.risk ? ecStep(diffDays(today, after.risk)) : undefined;
  const step = found?.step ?? 'soon';
  return (
    <Sheet title={t('ec.row')} onClose={onClose}>
      <p><strong>{step === 'over' ? t('ec.late', { date: formatDate(after!.testFrom, lang) }) : t(`ec.${step}`)}</strong></p>
      {found?.lastDay && <p>{t('ec.lastDay')}</p>}
      {step !== 'over' && <p>{t('ec.kinds')}</p>}
      <p>{t('ec.tell')}</p>
      <p>{t('ec.notRegular')}</p>
      <p className={cx(css.panel, css.warnPanel)}>{t('ec.consent')}</p>
      {after && (
        <>
          <p>{t('ec.test', { date: formatDate(after.testFrom, lang) })}</p>
          {after.pill && <p>{t('ec.irregular')}</p>}
          {after.spotting && <p>{t('ec.spotting')}</p>}
        </>
      )}
      <p>{t('ec.testMore')}</p>
      <p className="small">{t('contra.never100')}</p>
    </Sheet>
  );
}
