'use client';

import css from '@/components/app.module.css';
import { CallButtons, PregPage, Title } from '@/components/preg/common';
import { useI18n } from '@/i18n';

function Labour() {
  const { t } = useI18n();
  return (
    <div className={css.section}>
      <ul>{([1, 2, 3, 4] as const).map((n) => <li key={n}>{t(`pg.lab${n}`)}</li>)}</ul>
      <p>{t('pg.labNote')}</p>
      <p><strong>{t('pg.labWaters')}</strong></p>
      <p><strong>{t('pg.doNotWait')}</strong></p>
      <CallButtons />
    </div>
  );
}

export default function Page() {
  return <PregPage parent="/weeks/" title={<Title id="pg.labour" />}><Labour /></PregPage>;
}
