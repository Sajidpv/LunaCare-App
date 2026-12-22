'use client';

/* General ideas only. Its own list: nothing from the PMOS food or movement pages. */
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { PregPage, Title, usePregnancy, viewOf } from '@/components/preg/common';
import { cx } from '@/components/ui';
import { useI18n } from '@/i18n';

function Food() {
  const { profile } = useApp();
  const { t } = useI18n();
  const week = usePregnancy()?.week ?? 0;
  const list = <K extends Parameters<typeof t>[0]>(keys: K[]) => <ul>{keys.map((k) => <li key={k}>{t(k)}</li>)}</ul>;
  return (
    <>
      <p className={cx(css.panel, css.alert)}>{t('pg.general')}</p>
      {viewOf(profile).food && (
        <section className={css.section}>
          <h2 className="heading">{t('pg.foodTitle')}</h2>
          <p>{t('pg.f1')}</p>
          <p>{t('pg.f2')}</p>
          <p>{t('pg.f3')}</p>
          {list(['pg.g1', 'pg.g2', 'pg.g3', 'pg.g4', 'pg.g5'])}
          <h3 className="heading">{t('pg.dayTitle')}</h3>
          <p>{t(`pg.d${(week % 7) as 0 | 1 | 2 | 3 | 4 | 5 | 6}`)}</p>
          <p>{t('pg.snacks')}</p>
          <h3 className="heading">{t('pg.habitsTitle')}</h3>
          <p>{t('pg.habits')}</p>
          <h3 className="heading">{t('pg.leaveTitle')}</h3>
          {list(['pg.leave1', 'pg.leave2', 'pg.leave3'])}
          <p>{t('pg.caffeine')}</p>
          <p>{t('pg.kitchen')}</p>
        </section>
      )}
      <section className={css.section}>
        <h2 className="heading">{t('pg.moveTitle')}</h2>
        <p>{t('pg.moveAsk')}</p>
        <p className={cx(css.panel, css.warnPanel)}>{t('pg.moveStop')}</p>
        {list(['pg.move1', 'pg.move2', 'pg.move3', 'pg.move4'])}
      </section>
    </>
  );
}

export default function Page() {
  return <PregPage title={<Title id="pg.food" />}><Food /></PregPage>;
}
