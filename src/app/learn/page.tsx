'use client';

/* A few short articles. They say only what the app already states, with the source. */
import Link from 'next/link';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { GuideLink } from '@/components/prod/KitProducts';
import { Points } from '@/components/Points';
import { TopBar } from '@/components/TopBar';
import { buttonClass, cx } from '@/components/ui';
import { Strings, useI18n } from '@/i18n';

function Learn() {
  const { t } = useI18n();
  const { prefs } = useApp();
  const article = (title: string, text: string[], source?: string) => (
    <section className={cx(css.section, css.panel)}>
      <h2 className="heading">{title}</h2>
      <Points text={text} />
      {source && <p className={cx('small', css.muted)}>{source}</p>}
    </section>
  );
  return (
    <>
      <TopBar title={t('learn.title')} />
      <p className={css.muted}>{t('learn.review')}</p>
      {article(t('learn.cycleTitle'), [t('learn.cycle')], t('learn.cycleSource'))}
      {article(t('learn.firstTitle'), [t('first.gaps'), t('first.range'), t('first.bag'), t('first.change'), t('first.adult'), t('first.doctor')], t('learn.firstSource'))}
      {article(t('learn.doctorTitle'), [t('learn.doctor')])}
      {article(t('body.chart'), [t('body.caution'), t('body.learnMucus'), t('body.how'), t('body.learnWhy')])}
      {article(t('peri.title'), [t('peri.age'), t('peri.learn')])}
      <div className={cx(css.section, css.links)}>
        {/* In discreet mode the guide opens only from Kit. */}
        {!prefs.discreet && <GuideLink />}
        <Link href="/about/" className={buttonClass()}>{t('set.about')}</Link>
      </div>
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['ux', 'guide', 'extra', 'mode', 'prod']}>
      <Learn />
    </Strings>
  );
}
