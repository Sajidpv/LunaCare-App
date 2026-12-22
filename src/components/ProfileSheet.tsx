'use client';

import { Check } from 'lucide-react';
import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { isOtherAdult } from '@/lib/family';
import { newProfile } from '@/lib/profile';
import { MAX_PROFILES, type Stage } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { LIMITS } from '@/lib/limits';
import css from './app.module.css';
import { useApp } from './AppShell';
import { FamilyFields, withWho, type Who } from './FamilyFields';
import { OverviewLine } from './OverviewLine';
import { Safety } from './Safety';
import { Button, Choice, cx, Field, Sheet } from './ui';

export const STAGES: Stage[] = ['cycling', 'firstPeriods', 'pregnant'];

export function ProfileSheet({ onClose }: { onClose: () => void }) {
  const { data, profile, prefs, today } = useApp();
  const { t } = useI18n();
  const [who, setWho] = useState<Who>({});
  const [adding, setAdding] = useState(false);
  const [name, setName] = useState('');
  const [stage, setStage] = useState<Stage>('cycling');

  const select = (id: string) => {
    void getStore().setPrefs({ activeProfileId: id });
    onClose();
  };
  const add = () => {
    const next = withWho(newProfile(name.trim(), stage), who);
    void getStore().commit([{ put: { kind: 'profiles', value: next } }]);
    select(next.id);
  };

  return (
    <Sheet title={t('profile.switch')} onClose={onClose}>
      <Strings need={['extra']}>
      <ul className={css.list}>
        {data.profiles.map((p) => (
          <li key={p.id}>
            <button type="button" className={css.rowButton} onClick={() => select(p.id)} aria-current={p.id === profile.id}>
              <span className={css.grow}>
                {p.name}
                {p.relation && <span className={css.sub}>{t(`family.rel.${p.relation}`)}</span>}
                {!prefs.discreet && data.profiles.length > 1 && <OverviewLine profile={p} />}
              </span>
              {p.id === profile.id && <Check size={22} aria-label={t('profile.selected')} />}
            </button>
          </li>
        ))}
      </ul>
      {!prefs.discreet && data.profiles.length > 1 && <Safety text={t('estimate.safety')} />}
      {data.profiles.length > 1 && <p className={cx('small', css.muted)}>{t('family.pinSees')}</p>}
      {data.profiles.length >= MAX_PROFILES ? (
        <p className={css.muted}>{t('profile.limit', { n: MAX_PROFILES })}</p>
      ) : adding ? (
        <>
          <Field label={t('welcome.name')} value={name} maxLength={LIMITS.name} onChange={(e) => setName(e.target.value)} />
          <FamilyFields value={who} today={today} onChange={setWho} />
          <Choice
            label={t('welcome.stage')}
            options={STAGES.map((s) => [s, t(`stage.${s}`)] as const)}
            value={stage}
            onChange={(v) => v && setStage(v)}
          />
          {isOtherAdult({ ...who, stage }, today) && <p className={cx(css.panel, css.warnPanel)}>{t('family.consent')}</p>}
          {data.profiles.length === 1 && <p className={cx('small', css.muted)}>{t('family.pinSees')}</p>}
          <Button variant="primary" disabled={!name.trim()} onClick={add}>{t('action.add')}</Button>
        </>
      ) : (
        <Button onClick={() => setAdding(true)}>{t('profile.add')}</Button>
      )}
      </Strings>
    </Sheet>
  );
}
