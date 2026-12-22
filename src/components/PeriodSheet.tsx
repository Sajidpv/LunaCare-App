'use client';

import { useState } from 'react';
import { useI18n } from '@/i18n';
import { formatDate } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { ISODate, Period } from '@/lib/types';
import { useApp } from './AppShell';
import { Actions, Button, Confirm, DateField, Sheet, Switch } from './ui';
import { usePeriodSave } from './usePeriods';

/** Add a period (no `period`) or edit one. */
export function PeriodSheet(props: { period?: Period; start?: ISODate; onClose: () => void }) {
  const { profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const { period } = props;
  const [start, setStart] = useState(period?.start ?? props.start ?? '');
  const [end, setEnd] = useState(period?.end ?? '');
  const [exclude, setExclude] = useState(period?.excludeCycle ?? false);
  const [error, setError] = useState<string>();
  const [deleting, setDeleting] = useState(false);
  const { save, dialogs } = usePeriodSave();

  const submit = () => {
    if (!start) return setError(t('period.needStart'));
    const next: Period = { id: period?.id ?? newId(), profileId: profile.id, start };
    if (end) next.end = end;
    else if (period?.bleedThrough && period.bleedThrough >= start) next.bleedThrough = period.bleedThrough;
    if (exclude) next.excludeCycle = true;
    setError(save(next, t('today.started', { date: formatDate(start, lang) }), props.onClose));
  };

  return (
    <Sheet title={period ? t('period.edit') : t('today.otherDay')} onClose={props.onClose}>
      <DateField label={t('period.start')} value={start} max={today} error={error} onChange={setStart} />
      <DateField label={t('period.end')} value={end} min={start || undefined} max={today} onChange={setEnd} />
      {period && <Switch label={t('period.exclude')} checked={exclude} onChange={setExclude} />}
      <Actions>
        <Button onClick={props.onClose}>{t('action.close')}</Button>
        <Button variant="primary" onClick={submit}>{t('action.save')}</Button>
      </Actions>
      {period && <Button variant="plain" onClick={() => setDeleting(true)}>{t('period.delete')}</Button>}
      {dialogs}
      {deleting && period && (
        <Confirm
          danger
          title={t('period.delete')}
          body={t('period.deleteAsk', { date: formatDate(period.start, lang) })}
          confirm={t('action.delete')}
          onClose={() => setDeleting(false)}
          onConfirm={() => {
            props.onClose();
            run([{ remove: { kind: 'periods', id: period.id } }], t('period.deleted'));
          }}
        />
      )}
    </Sheet>
  );
}
