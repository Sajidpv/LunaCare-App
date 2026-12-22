'use client';

import { CircleAlert } from 'lucide-react';
import { Points } from '@/components/Points';
import { TopBar } from '@/components/TopBar';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { buttonClass, cx } from '@/components/ui';
import { Strings, useI18n } from '@/i18n';

const SOURCES = [
  {
    text: 'Teede HJ et al. Recommendations From the 2023 International Evidence-based Guideline for the Assessment and Management of Polycystic Ovary Syndrome. J Clin Endocrinol Metab 2023;108(10):2447–2469.',
    doi: '10.1210/clinem/dgad463',
  },
  {
    text: 'Teede HJ et al. Polyendocrine metabolic ovarian syndrome, the new name for polycystic ovary syndrome. Lancet 2026;407(10545):2329–2339.',
    doi: '10.1016/S0140-6736(26)00717-8',
  },
];

/* Sources for the pregnancy pages, kept in English. */
const PREG_SOURCES = [
  'Pregnancy pages: NHS (nhs.uk/pregnancy and Best Start in Life, week by week); RCOG, Your baby’s movements in pregnancy; WHO antenatal care recommendations, 2016.',
  'MoHFW/NHM SBA protocols; ASHA Module 6; NHSRC CHO manual on pregnancy and childbirth; ICMR Standard Treatment Workflow; NHM Td guidelines; PMSMA; ICMR-NIN Dietary Guidelines for Indians 2024.',
  'ASHA and helplines: PIB release 1606212; Kerala ASHA order (ashasoft.kerala.gov.in); Kerala Family Health Centre order 2017; ernakulam.nic.in, sdma.kerala.gov.in and Onmanorama (11 May 2025) for numbers. MoHFW notice on section 22, PC-PNDT Act.',
  'Kerala dish lists, day ideas, local food names and screen wording were written for this app. Nothing here has had clinical review yet.',
];

function About() {
  const { profile, prefs } = useApp();
  const { t } = useI18n();
  return (
    <>
      <TopBar title={t('about.title')} parent="/settings/" />
      <section className={cx(css.section, css.panel, css.warnPanel)}>
        <h2 className="heading">{t('about.emergencyTitle')}</h2>
        <p>{t('about.emergency')}</p>
        <a href="tel:112" className={buttonClass()}>{t('about.call112')}</a>
      </section>
      {profile.stage === 'pregnant' && <p className={cx(css.section, css.panel, css.alert)}>{t('preg.warning')}</p>}
      <section className={css.section}>
        <p>{t('signs.helpline')}</p>
        <a href="tel:14416" className={buttonClass()}>{t('signs.call14416')}</a>
      </section>
      {!prefs.discreet && <p className={css.section}>{t('about.worried')}</p>}
      <section className={css.section}>
        <p>{t('about.what')}</p>
        <h2 className="heading">{t('about.privacyTitle')}</h2>
        <Points text={[t('about.privacy'), t('privacy.noServer')]} />
        <h2 className="heading">{t('about.limitsTitle')}</h2>
        <Points Icon={CircleAlert} text={[t('pin.limits'), t('rem.cannot'), t('about.review')]} />
      </section>
      <details className={cx(css.section, css.details)}>
        <summary>{t('about.sources')}</summary>
        {SOURCES.map((s) => (
          <p key={s.doi}>
            <span lang="en">{s.text}</span>{' '}
            <a href={`https://doi.org/${s.doi}`} target="_blank" rel="noopener noreferrer" className={buttonClass('plain')}>
              {t('about.open')}
            </a>
          </p>
        ))}
        <p>{t('about.figo')}</p>
        <p>{t('about.acog')}</p>
        <p className={css.muted}>{t('about.own')}</p>
        <div lang="en">
          {PREG_SOURCES.map((x) => <p key={x} className="small">{x}</p>)}
        </div>
      </details>
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['pages', 'extra']}>
      <About />
    </Strings>
  );
}
