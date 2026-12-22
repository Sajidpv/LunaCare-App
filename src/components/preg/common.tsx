'use client';

/* Shared by every pregnancy screen: the danger signs, one tap away and never dismissible. */
import { useState, type ReactNode } from 'react';
import { useI18n, Strings } from '@/i18n';
import { pregnancyProgress } from '@/lib/cycle/pregnancy';
import { PREG_VIEW, type PregView, type Profile } from '@/lib/types';
import { telHref } from '@/lib/visits';
import { useApp } from '../AppShell';
import { TopBar } from '../TopBar';
import css from '../app.module.css';
import { buttonClass, cx, Sheet } from '../ui';

export const viewOf = (profile: Profile): PregView => profile.pregView ?? PREG_VIEW;

/** Null when the dates are missing or do not describe a current pregnancy. */
export function usePregnancy() {
  const { profile, today } = useApp();
  const progress = profile.pregnancy ? pregnancyProgress(profile.pregnancy, today) : null;
  return progress?.valid ? progress : null;
}

/** `tel:` opens only on her tap. */
export function CallButtons() {
  const { data, profile } = useApp();
  const { t } = useI18n();
  const hospital = data.contacts.find((c) => c.profileId === profile.id && c.role === 'hospital' && c.phone);
  return (
    <div className={css.stack}>
      <a href="tel:108" className={buttonClass('warn', true)}>{t('pg.call108')}</a>
      <a href="tel:112" className={buttonClass('outline', true)}>{t('pg.call112')}</a>
      {hospital && <a href={telHref(hospital.phone!)} className={buttonClass('outline', true)}>{t('pg.call', { name: hospital.name })}</a>}
    </div>
  );
}

function DangerList() {
  const { t } = useI18n();
  return (
    <>
      <h3 className="heading">{t('pg.goNow')}</h3>
      <ul>{([1, 2, 3, 4, 5, 6, 7, 8] as const).map((n) => <li key={n}>{t(`pg.danger${n}`)}</li>)}</ul>
      <p><strong>{t('pg.ambulance')}</strong></p>
      <CallButtons />
      <h3 className="heading">{t('pg.todayTitle')}</h3>
      <p>{t('pg.todayList')}</p>
      <p>{t('pg.mood')}</p>
      <p><strong>{t('pg.anyway')}</strong></p>
    </>
  );
}

export function WhenToCall({ label }: { label?: string }) {
  const { prefs } = useApp();
  const { t } = useI18n();
  const [open, setOpen] = useState(false);
  return (
    <>
      <button type="button" className={cx(css.panel, css.alert, css.whenToCall)} onClick={() => setOpen(true)} data-testid="when-to-call">
        {label ?? (prefs.discreet ? t('pg.pinnedDiscreet') : <><strong>{t('pg.whenTitle')}</strong> {t('pg.pinned')}</>)}
      </button>
      {open && <Sheet title={t('pg.whenTitle')} onClose={() => setOpen(false)}><DangerList /></Sheet>}
    </>
  );
}

function Page({ title, parent, children }: { title: ReactNode; parent?: string; children: ReactNode }) {
  const { profile } = useApp();
  const { t } = useI18n();
  // Another stage sees this line and nothing else: for privacy, and after a loss.
  if (profile.stage !== 'pregnant') return <TopBar title={t('pg.notForYou')} />;
  return (
    <>
      <TopBar title={title} parent={parent} />
      <WhenToCall />
      {children}
    </>
  );
}

/** A pregnancy screen: strings, the stage guard and the danger signs at the top. */
export function PregPage({ title, weeks, parent, children }: { title: ReactNode; weeks?: boolean; parent?: string; children: ReactNode }) {
  return (
    <Strings need={weeks ? ['preg', 'weeks'] : ['preg', 'care', 'pgpages']}>
      <Page title={title} parent={parent}>{children}</Page>
    </Strings>
  );
}

export function Title({ id }: { id: 'pg.moves' | 'pg.timer' | 'pg.checks' | 'pg.food' | 'pg.labour' | 'pg.pagesTitle' }) {
  return <>{useI18n().t(id)}</>;
}
