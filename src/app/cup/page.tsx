'use client';

/*
 * The cup guide for adults, and the plain page about every product for everyone else
 * (SPEC-CUP §5 and §6). The warning about toxic shock syndrome is never collapsed.
 */
import { ArrowLeft, ArrowRight, Phone, TriangleAlert } from 'lucide-react';
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { Points } from '@/components/Points';
import { WhatIUse } from '@/components/prod/WhatIUse';
import { TopBar } from '@/components/TopBar';
import { Actions, Button, buttonClass, cx } from '@/components/ui';
import { Strings, useI18n, type Key } from '@/i18n';
import { cupMode } from '@/lib/products';
import { PRODUCTS } from '@/lib/types';
import { getStore } from '@/lib/useStore';

const SOURCES: [string, string?][] = [
  ['FDA, Menstrual Cups', 'https://www.fda.gov/medical-devices/menstrual-product-options-facts-and-safe-use/menstrual-cups'],
  ['FDA, The Facts on Tampons', 'https://www.fda.gov/consumers/consumer-updates/facts-tampons-and-tampon-safety'],
  ['NHS, Toxic shock syndrome', 'https://www.nhs.uk/conditions/toxic-shock-syndrome/'],
  ['NHS, Tampons after giving birth', 'https://www.nhs.uk/common-health-questions/pregnancy/how-soon-can-i-use-tampons-after-giving-birth/'],
  ['NHS Inform Scotland, Choosing period products', 'https://www.nhsinform.scot/'],
  ['van Eijk and others, Lancet Public Health, 2019', 'https://pmc.ncbi.nlm.nih.gov/articles/PMC6669309/'],
  ['Bowman and Thwaites, cups and IUDs, 2023', 'https://pmc.ncbi.nlm.nih.gov/articles/PMC9863186/'],
  ['JAMA Patient Page, Menstrual cups', 'https://jamanetwork.com/journals/jama/fullarticle/2821547'],
  ['UNICEF, Guide to menstrual hygiene materials, 2019'],
  ['WHO and UN statement on virginity testing, 2018'],
  ["Center for Young Women's Health, Menstrual Cups", 'https://youngwomenshealth.org/guides/period-cups/'],
  ['Cleveland Clinic, Menstrual cup', 'https://health.clevelandclinic.org/menstrual-cup'],
  ['Deshabhimani, 18 January 2026'],
  ['NewsBytes, 20 January 2026'],
  ['Kerala Local Self Government Department, Kudumbashree, 2019', 'https://lsgkerala.gov.in/'],
];

/* Line drawings of a cup and, where one is used, a hand. */
const DRAWINGS = [
  // Folded into a C.
  'M62 30c22 0 34 10 34 24 0 20-18 40-36 40S36 80 40 62c3-13 14-8 14-18 0-8-6-14 8-14zM60 94v16M22 58c10-2 16 2 20 8',
  // The base pinched between two fingers.
  'M30 24h60c0 34-10 62-22 70H52C40 86 30 58 30 24zM60 94v18M16 70c14 0 24 6 30 14M104 70c-14 0-24 6-30 14',
  // Water over the cup.
  'M30 44h60c0 26-10 46-22 54H52C40 90 30 70 30 44zM60 98v14M48 8c0 8-8 8-8 16M68 8c0 8-8 8-8 16M88 8c0 8-8 8-8 16',
  // In a pan of boiling water.
  'M20 52h80v46c0 8-6 12-12 12H32c-6 0-12-4-12-12zM100 62h14M44 64h32c0 16-5 26-10 30h-12c-5-4-10-14-10-30zM44 40c-6-8 6-10 0-20M66 40c-6-8 6-10 0-20',
  // In a cotton bag.
  'M34 36c-12 16-16 34-12 58 2 12 12 16 38 16s36-4 38-16c4-24 0-42-12-58zM34 36h52M46 36c-8-18 6-22 14-6 8-16 22-12 14 6M48 62h24c0 14-4 22-8 26h-8c-4-4-8-12-8-26z',
];

const STEPS: { name: Key; text: Key[] }[] = [
  { name: 'cup.step.in', text: ['cup.step.in.1', 'cup.step.in.2'] },
  { name: 'cup.step.out', text: ['cup.step.out.1'] },
  { name: 'cup.step.clean', text: ['cup.step.clean.1'] },
  { name: 'cup.step.boil', text: ['cup.step.boil.1'] },
  { name: 'cup.step.store', text: ['cup.step.store.1'] },
];

function Steps() {
  const { t } = useI18n();
  const [at, setAt] = useState(0);
  const step = STEPS[at];
  return (
    <div className={css.panel} data-testid="cup-steps">
      <p className={css.muted} aria-live="polite">{t('cup.step.of', { n: at + 1, total: STEPS.length })}</p>
      <h3 className="heading">{t(step.name)}</h3>
      <svg className={css.drawing} viewBox="0 0 120 120" role="img" aria-label={t('cup.step.alt', { n: at + 1, name: t(step.name) })}>
        <path d={DRAWINGS[at]} />
      </svg>
      {step.text.map((key) => <p key={key} className={css.large}>{t(key)}</p>)}
      <Actions>
        <Button disabled={at === 0} onClick={() => setAt(at - 1)}><ArrowLeft size={18} aria-hidden />{t('action.back')}</Button>
        <Button variant="primary" disabled={at === STEPS.length - 1} onClick={() => setAt(at + 1)}>{t('action.next')}<ArrowRight size={18} aria-hidden /></Button>
      </Actions>
    </div>
  );
}

function Tss() {
  const { t } = useI18n();
  return (
    <section id="tss" className={cx(css.section, css.panel, css.warnPanel)} data-testid="tss">
      <h2 className={cx('heading', css.iconText)}><TriangleAlert size={24} strokeWidth={1.75} aria-hidden />{t('cup.tss.title')}</h2>
      <p>{t('cup.tss.about')}</p>
      <p>{t('cup.tss.signs')}</p>
      <p><strong>{t('cup.tss.act')}</strong></p>
      <p>{t('cup.tss.risk')}</p>
      <a href="tel:112" className={buttonClass()}><Phone size={18} aria-hidden />{t('cup.call')}</a>
    </section>
  );
}

function Sources() {
  const { t } = useI18n();
  return (
    <section id="sources" className={css.section}>
      <h2 className="heading">{t('cup.src.title')}</h2>
      <ul className={css.sources}>
        {SOURCES.map(([name, url]) => (
          <li key={name} lang="en">{url ? <a href={url} target="_blank" rel="noopener noreferrer">{name}</a> : name}</li>
        ))}
      </ul>
      <p className={css.muted}>{t('cup.src.note')}</p>
    </section>
  );
}

const ASK = ['iud', 'birth', 'tss', 'prolapse', 'allergy'] as const;
const FIXES = ['leak', 'hard', 'stuck', 'hurt', 'urine', 'no'] as const;
const PARTS = [
  ['good', 'cup.good.title'], ['ask', 'cup.ask.title'], ['tss', 'cup.tss.title'], ['size', 'cup.size.title'], ['steps', 'cup.step.title'],
  ['fix', 'cup.fix.title'], ['get', 'cup.get.title'], ['sources', 'cup.src.title'],
] as const;

function Full() {
  const { profile, toast } = useApp();
  const { t } = useI18n();
  const using = profile.products?.using ?? [];
  const heading = (id: string, title: Key) => <h2 id={id} className="heading">{t(title)}</h2>;
  const use = () => {
    const products = { ...profile.products, using: [...using, 'cup' as const] };
    void getStore().commit([{ put: { kind: 'profiles', value: { ...profile, products } } }]).then((ok) => ok && toast(t('cup.used')));
  };
  return (
    <>
      <Points text={t('cup.intro')} />
      <nav className={cx(css.section, css.links)} aria-label={t('cup.title')}>
        {PARTS.map(([id, title]) => (
          <Button key={id} variant="plain" onClick={() => document.getElementById(id)?.scrollIntoView()}>{t(title)}</Button>
        ))}
      </nav>
      <section className={css.section}>
        {heading('good', 'cup.good.title')}
        <Points text={[t('cup.good.1'), t('cup.good.2'), t('cup.good.3'), t('cup.good.4')]} />
        <h3 className="heading">{t('cup.less.title')}</h3>
        <Points text={[t('cup.less.1'), t('cup.less.2'), t('cup.less.3'), t('cup.less.4')]} />
      </section>
      <section className={css.section}>
        {heading('ask', 'cup.ask.title')}
        <ul>{ASK.map((k) => <li key={k}>{t(`cup.ask.${k}`)}</li>)}</ul>
        <p><strong>{t('cup.ask.stop')}</strong></p>
      </section>
      <Tss />
      <section className={css.section}>
        {heading('size', 'cup.size.title')}
        <p>{t('cup.size.1')}</p>
        <p>{t('cup.size.2')}</p>
      </section>
      <section className={css.section}>
        {heading('steps', 'cup.step.title')}
        <Steps />
      </section>
      <section className={css.section}>
        {heading('fix', 'cup.fix.title')}
        {FIXES.map((k) => (
          <div key={k}>
            <h3 className="heading">{t(`cup.fix.${k}`)}</h3>
            <p>{t(`cup.fix.${k}.1`)}</p>
          </div>
        ))}
      </section>
      <section className={css.section}>
        <h2 className="heading">{t('cup.virgin.title')}</h2>
        <p>{t('cup.virgin')}</p>
      </section>
      <section className={css.section}>
        {heading('get', 'cup.get.title')}
        <p>{t('cup.get.1')}</p>
        <p>{t('cup.get.2')}</p>
      </section>
      {profile.stage !== 'pregnant' && !using.includes('cup') && <Button variant="primary" wide onClick={use}>{t('cup.use')}</Button>}
      <Sources />
    </>
  );
}

/* Same order and weight for all five: what it is, how often to change, what to do after. */
function Plain() {
  const { profile } = useApp();
  const { t } = useI18n();
  return (
    <>
      <p>{t('cup.teen.adult')}</p>
      {PRODUCTS.map((p) => (
        <section key={p} className={cx(css.section, css.panel)}>
          <h2 className="heading">{t(`prod.${p}`)}</h2>
          <h3>{t('cup.teen.what')}</h3>
          <p>{t(`cup.teen.${p}.what`)}</p>
          <h3>{t('cup.teen.change')}</h3>
          <p>{t(`prod.fact.${p}`)}</p>
          <h3>{t('cup.teen.after')}</h3>
          <p>{t(`cup.teen.${p}.after`)}</p>
        </section>
      ))}
      <Tss />
      <p className={css.section}>{t('cup.virgin')}</p>
      <p><strong>{t('cup.teen.try')}</strong></p>
      {profile.birthYear === undefined && profile.stage !== 'firstPeriods' && (
        <div className={css.section}>
          <p className={css.muted}>{t('cup.teen.answer')}</p>
          <WhatIUse />
        </div>
      )}
      <Sources />
    </>
  );
}

function Cup() {
  const { profile, today } = useApp();
  const { t } = useI18n();
  const plain = cupMode(profile, today) === 'neutral';
  return (
    <>
      <TopBar title={t(plain ? 'cup.teen.title' : 'cup.title')} parent="/settings/" />
      {plain ? <Plain /> : <Full />}
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['cup', 'prod']}>
      <Cup />
    </Strings>
  );
}
