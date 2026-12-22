'use client';

/* The daily list: today's rows. */
import { Plus } from 'lucide-react';
import Link from 'next/link';
import { useState } from 'react';
import { useI18n } from '@/i18n';
import { addTick, itemsFor, removeTicks, setDose, type Row } from '@/lib/daily';
import { formatTime, timeLocal } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { RoutineItem, RoutineTick } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from './AppShell';
import css from './app.module.css';
import type { Editing } from './EntrySheet';
import { ChangeSheet, EntrySheet, PresetSheet } from './lazy';
import { Button, buttonClass, cx } from './ui';
import { useItemName } from './useItemName';

const SHOWN = 5;

export function TodayList() {
  const { data, profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const name = useItemName();
  const [all, setAll] = useState(false);
  const [editing, setEditing] = useState<Editing | null>(null);
  const [choosing, setChoosing] = useState<RoutineItem | null>(null);
  const using = profile.products?.using ?? [];
  const rows = itemsFor(data, profile, today, today);
  const fresh = () => getStore().getSnapshot().data;

  const add = (item: RoutineItem) => {
    const change = item.kind === 'change';
    if (change && using.length > 1) return setChoosing(item);
    const time = timeLocal();
    const tick: RoutineTick = { id: newId(), profileId: profile.id, itemId: item.id, date: today, time, ...(change && using[0] ? { product: using[0] } : {}) };
    run(addTick(fresh(), item, tick), t('daily.added', { name: name(item), time: formatTime(time, lang) }), [
      {
        label: t('action.edit'),
        run: () => {
          const saved = fresh().ticks.find((x) => x.id === tick.id);
          if (saved) setEditing({ type: 'tick', tick: saved, item });
        },
      },
    ]);
  };

  const toggleDose = (row: Extract<Row, { type: 'dose' }>) => {
    const time = timeLocal();
    const ops = setDose(fresh(), row.medicine, today, row.time, row.taken ? undefined : time, newId);
    run(ops, row.taken ? t('daily.removed') : t('daily.added', { name: row.medicine.name, time: formatTime(time, lang) }));
  };

  return (
    <section className={css.section}>
      <div className={css.headRow}>
        <h2 className="heading">{t('daily.title')}</h2>
        <Link href="/daily/?view=edit" className={buttonClass('plain')}>{t('daily.editList')}</Link>
      </div>
      {!rows.length && <p className={css.muted}>{t('daily.listEmpty')}</p>}
      <ul className={css.list}>
        {(all ? rows : rows.slice(0, SHOWN)).map((row) => {
          if (row.type === 'dose') {
            return (
              <li key={`${row.medicine.id} ${row.time}`} className={css.row}>
                <label className={css.check}>
                  <input type="checkbox" checked={row.taken} onChange={() => toggleDose(row)}
                    aria-label={t('daily.mark', { name: row.medicine.name })} />
                </label>
                <span className={css.grow}>
                  {row.medicine.name}
                  <span className={css.sub}>{formatTime(row.at ?? row.time, lang)}{row.skipped ? `, ${t('med.skipped')}` : ''}</span>
                </span>
              </li>
            );
          }
          const { item, ticks } = row;
          const last = ticks.at(-1);
          const detail = last && [
            ticks.length > 1
              ? t('daily.times', { n: ticks.length, time: formatTime(last.time, lang) })
              : formatTime(last.time, lang),
            last.meal ? t(`daily.${last.meal}`) : '',
          ].filter(Boolean).join(', ');
          return (
            <li key={item.id} className={css.row}>
              {item.repeat ? (
                <Button onClick={() => add(item)} aria-label={t('daily.add', { name: name(item) })}>
                  <Plus size={22} strokeWidth={1.75} aria-hidden />
                </Button>
              ) : (
                <label className={css.check}>
                  <input type="checkbox" checked={!!last} aria-label={t('daily.mark', { name: name(item) })}
                    onChange={() => (last ? run(removeTicks(fresh(), ticks), t('daily.removed')) : add(item))} />
                </label>
              )}
              {last ? (
                <button type="button" className={cx(css.rowButton, css.grow)} onClick={() => setEditing({ type: 'tick', tick: last, item })}>
                  <span className={css.grow}>
                    {name(item)}
                    <span className={css.sub}>{detail}</span>
                  </span>
                </button>
              ) : (
                <span className={css.grow}>{name(item)}</span>
              )}
            </li>
          );
        })}
      </ul>
      {rows.length > SHOWN && (
        <Button variant="plain" onClick={() => setAll(!all)}>{t(all ? 'action.showLess' : 'action.showAll')}</Button>
      )}
      {editing && <EntrySheet entry={editing} onClose={() => setEditing(null)} />}
      {choosing && <ChangeSheet onClose={() => setChoosing(null)} onEdit={(tick) => setEditing({ type: 'tick', tick, item: choosing })} />}
    </section>
  );
}

export function PresetOffer() {
  const { data, profile } = useApp();
  const { t } = useI18n();
  const [open, setOpen] = useState(false);
  const show =
    profile.stage !== 'pregnant' && !profile.daily?.presetOffered &&
    data.periods.some((p) => p.profileId === profile.id);
  if (!show) return null;
  return (
    <div className={cx(css.section, css.panel)}>
      <p>{t('daily.presetAsk')}</p>
      <Button onClick={() => setOpen(true)}>{t('daily.preset')}</Button>
      {open && <PresetSheet onClose={() => setOpen(false)} />}
    </div>
  );
}
