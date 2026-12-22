'use client';

import { Lock } from 'lucide-react';
import { useState, useSyncExternalStore } from 'react';
import { Points } from '@/components/Points';
import { RestoreBackup } from '@/components/Backup';
import { Blossom } from '@/components/Blossom';
import css from '@/components/app.module.css';
import { STAGES } from '@/components/ProfileSheet';
import { PregnancyDates, pregnancyRange, type Basis } from '@/components/Pregnancy';
import { Actions, Button, Choice, cx, DateField, Field, Stepper } from '@/components/ui';
import { useI18n, Strings } from '@/i18n';
import { planSave } from '@/lib/cycle/periods';
import { todayLocal } from '@/lib/dates';
import { newId } from '@/lib/id';
import { newProfile } from '@/lib/profile';
import type { Op } from '@/lib/store';
import type { Stage } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { LIMITS } from '@/lib/limits';

const STEPS = 4;

/** iOS Safari, not yet added to the Home Screen. */
const needsInstall = () =>
  /iPad|iPhone|iPod/.test(navigator.userAgent) && !matchMedia('(display-mode: standalone)').matches;

function Welcome() {
  const { t } = useI18n();
  const today = todayLocal();
  const [step, setStep] = useState(1);
  const [name, setName] = useState('');
  const [stage, setStage] = useState<Stage>('cycling');
  const [start, setStart] = useState('');
  const [end, setEnd] = useState('');
  const [cycle, setCycle] = useState<number>();
  const [basis, setBasis] = useState<Basis>('lmp');
  const [pregDate, setPregDate] = useState('');
  const [error, setError] = useState<string>();
  const [restoring, setRestoring] = useState(false);
  const ios = useSyncExternalStore(() => () => {}, needsInstall, () => false);

  const finish = async (withDates: boolean) => {
    const profile = newProfile(name.trim() || t('welcome.defaultName'), stage);
    const ops: Op[] = [];
    if (withDates && stage === 'pregnant') {
      const { min, max } = pregnancyRange(basis, today);
      if (pregDate >= min && pregDate <= max) profile.pregnancy = { basis, date: pregDate, startedOn: today };
    } else if (withDates) {
      if (cycle !== undefined && cycle >= 15 && cycle <= 90) profile.typicalCycle = cycle;
      if (start) {
        const candidate = { id: newId(), profileId: profile.id, start, ...(end ? { end } : {}) };
        const plan = planSave([], candidate, { today, periodLength: 5 });
        if (plan.kind === 'error') return setError(t(`period.${plan.reason}`));
        if (plan.kind === 'save') ops.push({ put: { kind: 'periods', value: plan.period } });
      }
    }
    ops.unshift({ put: { kind: 'profiles', value: profile } });
    const store = getStore();
    if (await store.commit(ops)) await store.setPrefs({ onboarded: true, activeProfileId: profile.id });
  };

  const heading = (text: string) => (
    <>
      <p className={cx('small', css.steps)}>{t('welcome.step', { step, total: STEPS })}</p>
      <h1 className={cx('title', css.statement)}>{text}</h1>
    </>
  );

  if (step === 1) {
    return (
      <>
        <Blossom size={72} className={css.blossomTop} />
        <h1 className={cx('statement', css.statement)}>
          <span lang="en">Choose your language</span>
          <br />
          <span lang="ml">ഭാഷ തിരഞ്ഞെടുക്കുക</span>
        </h1>
        <div className={css.stack}>
          {([['en', 'English'], ['ml', 'മലയാളം']] as const).map(([lang, label]) => (
            <Button key={lang} wide lang={lang} onClick={() => { void getStore().setPrefs({ lang }); setStep(2); }}>
              {label}
            </Button>
          ))}
        </div>
      </>
    );
  }

  const nav = (next: () => void, skip: () => void, label = t('action.next')) => (
    <div className={cx(css.section, css.stack)}>
      <Button variant="primary" wide onClick={next}>{label}</Button>
      <Actions>
        <Button variant="plain" onClick={() => setStep(step - 1)}>{t('action.back')}</Button>
        <Button variant="plain" onClick={skip}>{t('action.skip')}</Button>
      </Actions>
    </div>
  );

  return (
    <div className={css.stack}>
      {step === 2 && (
        <>
          {heading(t('privacy.onDevice'))}
          {ios && <p className={cx(css.panel, css.warnPanel)}>{t('privacy.iosInstall')}</p>}
          <Points text={t('privacy.noServer')} />
          <Points Icon={Lock} text={t('privacy.open')} />
          {nav(() => setStep(3), () => setStep(3))}
          {restoring ? (
            <Strings need={['extra']}><RestoreBackup /></Strings>
          ) : (
            <Button variant="plain" onClick={() => setRestoring(true)}>{t('welcome.restore')}</Button>
          )}
        </>
      )}
      {step === 3 && (
        <>
          {heading(t('welcome.about'))}
          <Field label={t('welcome.name')} value={name} maxLength={LIMITS.name} autoComplete="off" onChange={(e) => setName(e.target.value)} />
          <Choice label={t('welcome.stage')} value={stage} onChange={(v) => v && setStage(v)}
            options={STAGES.map((s) => [s, t(`stage.${s}`)] as const)} />
          {nav(() => setStep(4), () => { setName(''); setStage('cycling'); setStep(4); })}
        </>
      )}
      {step === 4 && (
        <>
          {stage === 'pregnant' ? (
            <>
              {heading(t('stage.pregnant'))}
              <PregnancyDates basis={basis} date={pregDate} today={today} onChange={(b, d) => { setBasis(b); setPregDate(d); }} />
            </>
          ) : (
            <>
              {heading(t('welcome.last'))}
              <DateField label={t('welcome.lastStart')} value={start} max={today} error={error} onChange={setStart} />
              <DateField label={t('welcome.lastEnd')} value={end} min={start || undefined} max={today} onChange={setEnd} />
              <Button variant="plain" onClick={() => { setStart(''); setEnd(''); }}>{t('welcome.dontRemember')}</Button>
              <Stepper label={t('welcome.cycle')} value={cycle} onChange={setCycle} step={1} min={15} max={90} />
              <Button variant="plain" onClick={() => setCycle(undefined)}>{t('welcome.notSure')}</Button>
            </>
          )}
          {nav(() => void finish(true), () => void finish(false), t('welcome.finish'))}
        </>
      )}
    </div>
  );
}

export default function Page() {
  return (
    <Strings need={['pages']}>
      <Welcome />
    </Strings>
  );
}
