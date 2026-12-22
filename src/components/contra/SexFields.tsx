'use client';

/* The log sheet's sex notes and method effects. Never shown in discreet mode. */
import { useState } from 'react';
import { useI18n } from '@/i18n';
import { adultGate, offered, withContra } from '@/lib/contra';
import { currentUse } from '@/lib/cycle/method';
import type { DayLog, SymptomId } from '@/lib/types';
import { useSymptomName } from '../useSymptomName';
import { useApp } from '../AppShell';
import { Button, Choice, Confirm, Multi, Switch } from '../ui';
import { markPinAsked, PinAsk, save, usePinAsk } from './Pin';

export interface SexValue {
  intimacy?: DayLog['intimacy'];
  sex?: DayLog['sex'];
  ec?: DayLog['ec'];
}

export function SexFields({ value, onChange }: { value: SexValue; onChange: (v: SexValue) => void }) {
  const { t } = useI18n();
  const by = value.sex?.by ?? [];
  const sex = (patch: NonNullable<DayLog['sex']>) => {
    const next = { ...value.sex, ...patch };
    onChange({ ...value, sex: next.by?.length || next.broke ? next : undefined });
  };
  const { profile } = useApp();
  return (
    <>
      <Choice label={t('log.intimacy')} value={value.intimacy ?? 'none'}
        onChange={(i) => onChange({ ...value, intimacy: i === 'none' || !i ? undefined : i })}
        options={[['none', t('sex.none')], ['protected', t('intimacy.protected')], ['unprotected', t('intimacy.unprotected')]]} />
      <Multi label={t('contra.method')} value={by} onChange={(next) => sex({ by: next })}
        options={[['condom', t('sex.condom')] as const, ...(profile.stage === 'cycling' && currentUse(profile) ? [['method', t('sex.method')] as const] : [])]} />
      <Switch label={t('sex.broke')} checked={!!value.sex?.broke} onChange={(broke) => sex({ broke: broke || undefined })} />
      <Choice label={t('ec.taken')} clearable value={value.ec} onChange={(ec) => onChange({ ...value, ec })}
        options={[['pill', t('ec.pill')], ['iud', t('ec.iud')]]} />
    </>
  );
}

/** Where an adult finds sex notes while they are off. */
export function SexOffer() {
  const { profile, today } = useApp();
  const { t } = useI18n();
  const askPin = usePinAsk();
  const [step, setStep] = useState<'closed' | 'age' | 'pin'>('closed');
  const gate = adultGate(profile, today);
  const on = () => {
    const next = { ...(gate === 'ask' ? withContra(profile, { adult: true }) : profile), showIntimacy: true };
    if (askPin(profile)) {
      save(markPinAsked(next));
      setStep('pin');
    } else {
      save(next);
      setStep('closed');
    }
  };
  if (gate === 'hidden') return null;
  return (
    <>
      {!profile.showIntimacy && <Button onClick={() => (gate === 'ask' ? setStep('age') : on())}>{t('sex.add')}</Button>}
      {step === 'age' && (
        <Confirm title={t('sex.add')} body={t('sex.adultAsk')} confirm={t('action.yes')}
          onClose={() => setStep('closed')} onConfirm={on} />
      )}
      {step === 'pin' && <PinAsk onClose={() => setStep('closed')} />}
    </>
  );
}

export function Effects(props: {
  value: NonNullable<DayLog['effects']>;
  onChange: (v: NonNullable<DayLog['effects']>) => void;
  symptoms: SymptomId[];
  onSymptoms: (v: SymptomId[]) => void;
}) {
  const { profile } = useApp();
  const { t } = useI18n();
  const name = useSymptomName();
  const offer = offered(currentUse(profile)!.method);
  return (
    <>
      <Multi label={t('contra.effects')} value={props.value} onChange={props.onChange}
        options={offer.effects.map((e) => [e, t(`effect.${e}`)] as const)} />
      {!!offer.symptoms.length && (
        <Multi label={t('contra.effects')} value={props.symptoms} onChange={props.onSymptoms}
          options={offer.symptoms.map((s) => [s, name(s)] as const)} />
      )}
    </>
  );
}
