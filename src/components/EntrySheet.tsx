'use client';

import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { isTeen } from '@/lib/bodysigns';
import { removeTicks, setDose } from '@/lib/daily';
import { timeLocal } from '@/lib/dates';
import { newId } from '@/lib/id';
import { MEALS, type ISODate, type KitItem, type ProductId, type RoutineItem, type RoutineTick } from '@/lib/types';
import { LIMITS } from '@/lib/limits';
import { useApp } from './AppShell';
import css from './app.module.css';
import { Actions, Button, Choice, DateField, Field, Sheet } from './ui';
import { useItemName } from './useItemName';

export type Editing =
  | { type: 'tick'; tick: RoutineTick; item?: RoutineItem }
  | { type: 'dose'; medicine: KitItem; scheduled: string; at: string; date: ISODate; skipped?: boolean };

function AmountField({ value, onChange }: { value: string; onChange: (v: string) => void }) {
  const { t } = useI18n();
  return <Field label={t('prod.amount')} inputMode="numeric" value={value} onChange={(e) => onChange(e.target.value.replace(/\D/g, '').slice(0, 3))} />;
}

function Fact({ product }: { product: ProductId }) {
  const { t } = useI18n();
  return <p className={css.muted}>{t(`prod.fact.${product}`)}</p>;
}

export function EntrySheet({ entry, onClose }: { entry: Editing; onClose: () => void }) {
  const { data, profile, today, run } = useApp();
  const { t } = useI18n();
  const name = useItemName();
  const tick = entry.type === 'tick' ? entry.tick : undefined;
  const kind = entry.type === 'tick' ? entry.item?.kind : undefined;
  const title = entry.type === 'tick' ? name(entry.item) : entry.medicine.name;
  const freeText = !(kind === 'meal' && isTeen(profile, today));

  const [time, setTime] = useState(entry.type === 'tick' ? entry.tick.time : entry.at);
  const [date, setDate] = useState(entry.type === 'tick' ? entry.tick.date : entry.date);
  const [meal, setMeal] = useState(tick?.meal);
  const [minutes, setMinutes] = useState(tick?.minutes?.toString() ?? '');
  const [note, setNote] = useState(tick?.note ?? '');
  const [error, setError] = useState<string>();
  const [amount, setAmount] = useState(tick?.amountMl?.toString() ?? '');
  const cup = tick?.product === 'cup';
  const asksAmount = cup && (!!profile.products?.cup?.askAmount || tick?.amountMl !== undefined);

  const timed = kind === 'exercise' || kind === 'rest' || kind === 'sleep';

  const save = () => {
    if (!time || !date) return;
    if (date > today || (date === today && time > timeLocal())) return setError(t('daily.future'));
    if (entry.type === 'dose') {
      run(setDose(data, entry.medicine, entry.date, entry.scheduled, time, newId, entry.skipped), t('today.noted'));
    } else {
      const next: RoutineTick = { ...entry.tick, date, time };
      delete next.meal;
      delete next.minutes;
      delete next.note;
      if (asksAmount) {
        delete next.amountMl;
        const ml = Math.round(Number(amount));
        if (amount !== '' && ml >= 0 && ml <= 100) next.amountMl = ml;
      }
      if (meal) next.meal = meal;
      const n = Math.round(Number(minutes));
      if (timed && minutes !== '' && n >= 0 && n <= 1440) next.minutes = n;
      if (note.trim()) next.note = note.trim();
      run([{ put: { kind: 'ticks', value: next } }], t('today.noted'));
    }
    onClose();
  };

  const remove = () => {
    const ops =
      entry.type === 'tick'
        ? removeTicks(data, [entry.tick])
        : setDose(data, entry.medicine, entry.date, entry.scheduled, undefined, newId);
    run(ops, t('daily.removed'));
    onClose();
  };

  return (
    <Sheet title={t('daily.editEntry', { name: title })} onClose={onClose}>
      <Field label={t('daily.time')} type="time" value={time} error={error} onChange={(e) => setTime(e.target.value)} />
      {entry.type === 'tick' && <DateField label={t('daily.date')} value={date} max={today} onChange={setDate} />}
      {kind === 'meal' && (
        <Choice label={t('daily.meal')} clearable value={meal} onChange={setMeal}
          options={MEALS.map((m) => [m, t(`daily.${m}`)] as const)} />
      )}
      {timed && (
        <Field label={t('daily.minutes')} type="number" inputMode="numeric" min={0} max={1440} value={minutes} onChange={(e) => setMinutes(e.target.value)} />
      )}
      {entry.type === 'tick' && freeText && (
        <Field
          label={t(kind === 'meal' ? 'daily.what' : kind === 'exercise' ? 'daily.whatExercise' : 'daily.note')}
          value={note}
          maxLength={LIMITS.tickNote}
          onChange={(e) => setNote(e.target.value)}
        />
      )}
      {kind === 'change' && tick?.product && (
        <Strings need={['prod']}>
          {asksAmount && <AmountField value={amount} onChange={setAmount} />}
          <Fact product={tick.product} />
        </Strings>
      )}
      <Actions>
        <Button onClick={remove}>{t('action.delete')}</Button>
        <Button variant="primary" onClick={save}>{t('action.save')}</Button>
      </Actions>
    </Sheet>
  );
}
