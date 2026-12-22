'use client';

import { useState } from 'react';
import { useI18n } from '@/i18n';
import { emptyLog, isEmptyLog, isPeriodDay } from '@/lib/daily';
import { formatDate } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { DayLog, ISODate } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from './AppShell';
import { Actions, Button, Sheet } from './ui';
import { usePeriodSave } from './usePeriods';

export const PAINS = [0, 1, 2, 3] as const;

/** Saves changes to one day, then asks about a new period if the flow suggests one. */
export function useDayLog(date: ISODate, onDone?: () => void) {
  const { profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const [asking, setAsking] = useState(false);
  const { save, dialogs } = usePeriodSave();

  const current = () => {
    const found = getStore().getSnapshot().data.logs.find((l) => l.profileId === profile.id && l.date === date);
    return { existing: found, log: found ?? emptyLog(newId(), profile.id, date) };
  };

  const write = (patch: Partial<DayLog>) => {
    const { existing, log } = current();
    const next = Object.fromEntries(
      Object.entries({ ...log, ...patch }).filter(([, v]) => v !== undefined),
    ) as unknown as DayLog;
    if (!isEmptyLog(next)) run([{ put: { kind: 'logs', value: next } }], t('today.noted'));
    else if (existing) run([{ remove: { kind: 'logs', id: existing.id } }], t('today.noted'));

    const bleeding = patch.flow && patch.flow !== 'none' && patch.flow !== 'spotting';
    const data = getStore().getSnapshot().data;
    if (bleeding && patch.flow !== log.flow && profile.stage !== 'pregnant' && !isPeriodDay(data, profile, date, today)) {
      setAsking(true);
    } else onDone?.();
  };

  const finish = () => {
    setAsking(false);
    onDone?.();
  };

  const question = asking && (
    <Sheet title={t(profile.contra && profile.hormonal ? 'log.askBleed' : 'log.askPeriod')} onClose={finish}>
      <Actions>
        <Button onClick={finish}>{t('log.askNo')}</Button>
        <Button
          variant="primary"
          onClick={() => {
            setAsking(false);
            const failed = save({ id: newId(), profileId: profile.id, start: date }, t('today.started', { date: formatDate(date, lang) }), onDone);
            if (failed) onDone?.();
          }}
        >
          {t('log.askYes')}
        </Button>
      </Actions>
    </Sheet>
  );

  return { write, dialogs: <>{question}{dialogs}</> };
}
