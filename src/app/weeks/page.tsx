'use client';

import Link from 'next/link';
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { PregPage, Title, usePregnancy, viewOf, WhenToCall } from '@/components/preg/common';
import { Actions, Button, buttonClass, cx } from '@/components/ui';
import { useI18n, type Key } from '@/i18n';
import { hasSize, weekBand } from '@/lib/pregnancy/weeks';
import { getStore } from '@/lib/useStore';

const SOURCE = 'https://www.nhs.uk/best-start-in-life/pregnancy/week-by-week-guide-to-pregnancy/';

function Week() {
  const { profile, toast } = useApp();
  const { t } = useI18n();
  const progress = usePregnancy();
  const view = viewOf(profile);
  const [chosen, setChosen] = useState<number>();
  const week = chosen ?? Math.min(progress?.week ?? 0, 41);
  const band = weekBand(week);
  // Weeks 0–3 share one page.
  const step = (by: 1 | -1) => setChosen(by < 0 ? (week <= 4 ? 3 : week - 1) : week < 4 ? 4 : week + 1);

  if (!view.baby) {
    return (
      <div className={cx(css.section, css.stack)}>
        <p>{t('pg.isHidden')}</p>
        <Link href="/settings/#pregnancy" className={buttonClass()}>{t('pg.settings')}</Link>
      </div>
    );
  }
  const hide = () => {
    const value = { ...profile, pregView: { ...view, baby: false } };
    void getStore().commit([{ put: { kind: 'profiles', value } }]).then((ok) => ok && toast(t('pg.hidden')));
  };
  return (
    <>
      <h2 className="statement" aria-live="polite">
        {band === 'w0' ? t('pg.weekFirst') : band === 'w41' ? t('pg.weekLate') : t('pg.week', { n: week })}
      </h2>
      {view.sizes && hasSize(band) && <p className={css.lead}>{t('pg.sizeLine', { size: t(`wk.${band}.size` as Key) })}</p>}
      <section className={css.section}>
        <p>{t(`wk.${band}.baby` as Key)}</p>
        {band === 'w41' ? (
          <p><strong>{t('pg.past41')}</strong></p>
        ) : (
          <>
            <h3 className="heading">{t('pg.forYou')}</h3>
            {band === 24 && <p><strong>{t('wk.24.urgent')}</strong></p>}
            <p>{t(`wk.${band}.you` as Key)}</p>
          </>
        )}
      </section>
      <WhenToCall />
      <p className={cx(css.section, css.muted)}>{t('pg.average')}</p>
      <p><a href={SOURCE} target="_blank" rel="noopener noreferrer" className={buttonClass('plain')}>{t('pg.source')}</a></p>
      <Actions>
        <Button disabled={week <= 3} onClick={() => step(-1)}>{t('pg.earlier')}</Button>
        <Button disabled={week >= 41} onClick={() => step(1)}>{t('pg.later')}</Button>
      </Actions>
      <div className={cx(css.section, css.links)}>
        <Link href="/weeks/labour/" className={buttonClass()}>{t('pg.labour')}</Link>
        <Button variant="plain" onClick={hide}>{t('pg.hide')}</Button>
      </div>
    </>
  );
}

export default function Page() {
  return <PregPage weeks title={<Title id="pg.pagesTitle" />}><Week /></PregPage>;
}
