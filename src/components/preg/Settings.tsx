'use client';

import { useState } from 'react';
import { useI18n } from '@/i18n';
import type { PregView } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from '../AppShell';
import { LossSheet } from '../lazy';
import { Button, Confirm, Switch } from '../ui';
import css from '../app.module.css';
import { viewOf } from './common';

export function PregSettings() {
  const { data, profile, run } = useApp();
  const { t } = useI18n();
  const [sheet, setSheet] = useState<'loss' | 'delete' | null>(null);
  const view = viewOf(profile);
  const notes = [
    ...data.movements.filter((x) => x.profileId === profile.id).map((x) => ({ kind: 'movements' as const, id: x.id })),
    ...data.tightenings.filter((x) => x.profileId === profile.id).map((x) => ({ kind: 'tightenings' as const, id: x.id })),
  ];
  const set = (patch: Partial<PregView>) =>
    void getStore().commit([{ put: { kind: 'profiles', value: { ...profile, pregView: { ...view, ...patch } } } }]);
  return (
    <div className={css.stack}>
      {profile.stage === 'pregnant' && (
        <div>
          <Switch label={t('set.showBaby')} checked={view.baby} onChange={(baby) => set({ baby })} />
          <Switch label={t('set.showSizes')} checked={view.sizes} onChange={(sizes) => set({ sizes })} />
          <Switch label={t('set.showFood')} checked={view.food} onChange={(food) => set({ food })} />
          <Switch label={t('set.showWeek')} checked={view.week} onChange={(week) => set({ week })} />
        </div>
      )}
      <Button variant="plain" onClick={() => setSheet('loss')}>{t('set.lossLink')}</Button>
      {!!notes.length && <Button onClick={() => setSheet('delete')}>{t('set.delPregNotes')}</Button>}
      {sheet === 'loss' && <LossSheet onClose={() => setSheet(null)} />}
      {sheet === 'delete' && (
        <Confirm danger title={t('set.delPregNotes')} body={t('set.delPregNotesAsk')} confirm={t('action.delete')}
          onClose={() => setSheet(null)}
          onConfirm={() => { run(notes.map((remove) => ({ remove })), t('daily.removed')); setSheet(null); }} />
      )}
    </div>
  );
}
