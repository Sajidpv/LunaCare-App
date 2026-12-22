'use client';

import { useState } from 'react';
import { useI18n } from '@/i18n';
import { activeItems } from '@/lib/daily';
import { newId } from '@/lib/id';
import type { Op } from '@/lib/store';
import type { RoutineItem } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from './AppShell';
import { Actions, Button, Sheet, Switch } from './ui';

const PRESET = ['water', 'meal', 'change', 'rest', 'compress', 'stretch'] as const;
type PresetId = (typeof PRESET)[number];

/** Nothing is added without her ticking it. */
export function PresetSheet({ onClose }: { onClose: () => void }) {
  const { data, profile, run } = useApp();
  const { t } = useI18n();
  const items = activeItems(data, profile.id);
  const label = (id: PresetId) => t(`daily.${id}`);
  const have = (id: PresetId) =>
    items.some((i) => (id === 'compress' || id === 'stretch' ? i.name === label(id) : i.kind === id));
  const [chosen, setChosen] = useState<PresetId[]>([]);

  const offered = { ...profile, daily: { hidden: profile.daily?.hidden ?? false, presetOffered: true } };
  const done = (ops: Op[]) => {
    const mark: Op = { put: { kind: 'profiles', value: offered } };
    if (ops.length) run([...ops, mark], t('today.noted'));
    else void getStore().commit([mark]);
    onClose();
  };
  const add = () => {
    let order = Math.max(0, ...items.map((i) => i.order));
    done(
      chosen.map((id): Op => {
        const archived = data.routines.find((r) => r.profileId === profile.id && r.archived && r.kind === id);
        const value: RoutineItem = archived
          ? { ...archived, archived: false, show: 'period', order: ++order }
          : {
              id: newId(),
              profileId: profile.id,
              order: ++order,
              show: 'period',
              ...(id === 'compress' || id === 'stretch'
                ? { kind: 'custom', name: label(id), repeat: id === 'compress' }
                : { kind: id, repeat: true }),
            };
        return { put: { kind: 'routines', value } };
      }),
    );
  };

  return (
    <Sheet title={t('daily.preset')} onClose={() => done([])}>
      <p>{t('daily.presetChoose')}</p>
      <div>
        {PRESET.map((id) => (
          <Switch
            key={id}
            label={label(id)}
            hint={have(id) ? t('daily.presetHave') : id === 'compress' ? t('daily.compressNote') : undefined}
            checked={have(id) || chosen.includes(id)}
            onChange={(on) => !have(id) && setChosen(on ? [...chosen, id] : chosen.filter((x) => x !== id))}
          />
        ))}
      </div>
      <Actions>
        <Button onClick={() => done([])}>{t('daily.presetNotNow')}</Button>
        <Button variant="primary" disabled={!chosen.length} onClick={add}>{t('action.add')}</Button>
      </Actions>
    </Sheet>
  );
}
