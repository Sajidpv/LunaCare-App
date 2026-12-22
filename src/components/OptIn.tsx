'use client';

/* Turning body signs on. It is never prompted by logged data. */
import { useState } from 'react';
import { useI18n } from '@/i18n';
import { isMinor } from '@/lib/age';
import { SIGNS, type Profile, type SignId } from '@/lib/types';
import { useApp } from './AppShell';
import css from './app.module.css';
import { Button, Choice, Multi, Sheet, Switch } from './ui';

export function OptInSheet({ onClose, onDone }: { onClose: () => void; onDone?: () => void }) {
  const { profile, today, run } = useApp();
  const { t } = useI18n();
  const old = profile.bodySigns;
  const [told, setTold] = useState(old?.told);
  const [adult, setAdult] = useState(old?.adult);
  const [track, setTrack] = useState<SignId[]>(old?.track ?? [...SIGNS]);
  const [showWeight, setWeight] = useState(old?.showWeight ?? false);
  const [showWaist, setWaist] = useState(old?.showWaist ?? false);
  const young = profile.stage === 'firstPeriods' || isMinor(profile, today);

  const turnOn = () => {
    const full = adult === true && !young;
    const bodySigns: NonNullable<Profile['bodySigns']> = {
      enabled: true,
      track: full ? track : ['acne', 'hairGrowth'],
      showWeight: full && showWeight,
      showWaist: full && showWaist,
      hideFood: old?.hideFood ?? false,
      level: old?.level ?? 'beginner',
      ...(adult === undefined ? {} : { adult }),
      ...(told === undefined ? {} : { told }),
    };
    run([{ put: { kind: 'profiles', value: { ...profile, bodySigns } } }], t('today.noted'));
    onClose();
    onDone?.();
  };

  return (
    <Sheet title={t('signs.condition')} onClose={onClose}>
      <p>{t('signs.keeps')}</p>
      <Choice label={t('signs.told')} clearable value={told} onChange={setTold}
        options={[['yes', t('action.yes')], ['no', t('action.no')], ['skip', t('signs.toldSkip')]]} />
      {!young && (
        <Choice label={t('signs.age')} value={adult === undefined ? undefined : adult ? 'yes' : 'no'}
          onChange={(v) => setAdult(v === 'yes')} options={[['yes', t('action.yes')], ['no', t('action.no')]]} />
      )}
      {adult && !young && (
        <>
          <Multi label={t('signs.choose')} value={track} onChange={setTrack}
            options={SIGNS.map((s) => [s, t(`signs.${s}`)] as const)} />
          <div>
            <p className={css.muted}>{t('signs.optional')}</p>
            <Switch label={t('signs.trackWeight')} checked={showWeight} onChange={setWeight} />
            <Switch label={t('signs.trackWaist')} checked={showWaist} onChange={setWaist} />
          </div>
        </>
      )}
      <Button variant="primary" onClick={turnOn}>{t('signs.turnOn')}</Button>
    </Sheet>
  );
}
