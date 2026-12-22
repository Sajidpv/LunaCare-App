'use client';

/* What was done on one day. Apart from the list, so that Today does not download it. */
import Link from 'next/link';
import { useState } from 'react';
import { Strings, useI18n, type Key } from '@/i18n';
import { timeline } from '@/lib/daily';
import { formatTime } from '@/lib/dates';
import type { ISODate } from '@/lib/types';
import { useApp } from './AppShell';
import css from './app.module.css';
import type { Editing } from './EntrySheet';
import { EntrySheet } from './lazy';
import { buttonClass } from './ui';
import { useItemName } from './useItemName';
import { useSymptomName } from './useSymptomName';

/** What was done on one day, in time order; flow, pain and mood follow without a time. */
export function Timeline({ date }: { date: ISODate }) {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const name = useItemName();
  const symptomName = useSymptomName();
  const [editing, setEditing] = useState<Editing | null>(null);
  const { entries, log } = timeline(data, profile.id, date);
  const day: [Key, string][] = [];
  if (log?.flow) day.push(['log.flow', t(`flow.${log.flow}`)]);
  if (log?.pain !== undefined) day.push(['log.pain', t(`pain.${log.pain}`)]);
  if (log?.moods.length) day.push(['log.mood', log.moods.map((m) => t(`mood.${m}`)).join(', ')]);
  if (log?.symptoms.length) day.push(['log.symptoms', log.symptoms.map(symptomName).join(', ')]);
  if (log?.note) day.push(['log.note', log.note]);
  if (date > today) return null;

  return (
    <div>
      <div className={css.headRow}>
        <h3 className="heading">{t('daily.timeline')}</h3>
        <Link href="/daily/" className={buttonClass('plain')}>{t('daily.history')}</Link>
      </div>
      {!entries.length && !day.length && <p className={css.muted}>{t('daily.timelineEmpty')}</p>}
      <ul className={css.list}>
        {entries.map((e) => {
          const product = e.type === 'tick' ? e.tick.product : undefined;
          const label = e.type !== 'tick' ? (e.medicine?.name ?? t('daily.custom'))
            : !product ? name(e.item)
            : e.tick.out ? `${t(`prod.${product}`)}: ${t('prod.out')}` : t(`prod.did.${product}`);
          const detail =
            e.type === 'tick'
              ? [
                  e.tick.meal && t(`daily.${e.tick.meal}`),
                  e.tick.note,
                  e.tick.minutes !== undefined && t('daily.minutesValue', { n: e.tick.minutes }),
                  e.tick.amountMl !== undefined && `${e.tick.amountMl} mL`,
                ].filter(Boolean).join(', ')
              : e.skipped ? t('med.skipped') : '';
          const open = () => {
            if (e.type === 'tick') setEditing({ type: 'tick', tick: e.tick, item: e.item });
            else if (e.medicine) {
              setEditing({ type: 'dose', medicine: e.medicine, scheduled: e.scheduled, at: e.time, date, skipped: e.skipped });
            }
          };
          return (
            <li key={e.type === 'tick' ? e.tick.id : `${e.medicine?.id} ${e.scheduled}`}>
              <button type="button" className={css.rowButton} onClick={open}>
                <span className={css.when}>{formatTime(e.time, lang)}</span>
                <span className={css.grow}>
                  {label}
                  {detail && <span className={css.sub}>{detail}</span>}
                </span>
              </button>
            </li>
          );
        })}
        {day.map(([key, value]) => (
          <li key={key} className={css.row}>
            <span className={css.when}>{t(key)}</span>
            <span className={css.grow}>{value}</span>
          </li>
        ))}
      </ul>
      {entries.some((e) => e.type === 'tick' && e.tick.amountMl !== undefined) && (
        <Strings need={['prod']}><CupTotal ml={entries.reduce((n, e) => n + (e.type === 'tick' ? (e.tick.amountMl ?? 0) : 0), 0)} /></Strings>
      )}
      {editing && <EntrySheet entry={editing} onClose={() => setEditing(null)} />}
    </div>
  );
}

function CupTotal({ ml }: { ml: number }) {
  const { t } = useI18n();
  return <p className={css.muted}>{t('prod.total', { n: ml })}</p>;
}
