'use client';

/* The pill pack: its fields, its day, and a pill not marked. Never what to do about a miss. */
import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { setDose } from '@/lib/daily';
import { newId } from '@/lib/id';
import { packDay, unmarkedPill } from '@/lib/medicines';
import type { KitItem } from '@/lib/types';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Button, Choice, cx, DateField } from '../ui';

export type PackValue = NonNullable<KitItem['pack']>;

interface Props {
  value: PackValue;
  onChange: (value: PackValue) => void;
  start: string;
  onStart: (value: string) => void;
  existing: boolean;
}

function Fields({ value, onChange, start, onStart, existing }: Props) {
  const { profile, today } = useApp();
  const { t } = useI18n();
  return (
    <>
      {profile.stage === 'pregnant' && <p className={cx(css.panel, css.warnPanel)}>{t('pack.askDoctor')}</p>}
      <Choice label={t('pack.title')} hint={t('pack.which')} value={value.type} onChange={(type) => type && onChange({ type })}
        options={[['21', t('pack.21')], ['28', t('pack.28')], ['continuous', t('pack.cont')]]} />
      {value.type === 'continuous' && <p>{t('pack.contNote')}</p>}
      {value.type === '28' && (
        <Choice label={t('pack.inactive')} clearable value={value.inactive} onChange={(inactive) => onChange({ ...value, inactive })}
          options={[[7, '7'], [4, '4'], [2, '2']]} />
      )}
      <DateField label={t('pack.first')} value={start} max={today} onChange={onStart} />
      {existing && <Button onClick={() => onStart(today)}>{t('pack.today')}</Button>}
      <p className="small">{t('pack.sick')} {t('pack.missed')}</p>
    </>
  );
}

export const PackFields = (props: Props) => <Strings need={['mode']}><Fields {...props} /></Strings>;

function Day({ item }: { item: KitItem }) {
  const { today } = useApp();
  const { t } = useI18n();
  if (!item.start || today < item.start) return null;
  const n = packDay(item, today);
  return <span className={css.sub}>{n === 28 ? t('pack.new') : t('pack.day', { n, total: 28 })}</span>;
}

export const PackDay = ({ item }: { item: KitItem }) => <Strings need={['mode']}><Day item={item} /></Strings>;

function Unmarked() {
  const { data, profile, today, run } = useApp();
  const { t } = useI18n();
  const [told, setTold] = useState(false);
  const due = data.items.flatMap((item) => {
    const date = item.profileId === profile.id && profile.stage !== 'pregnant' ? unmarkedPill(data, item, today) : undefined;
    return date ? [{ item, date }] : [];
  });
  const mark = (item: KitItem, date: string, skipped: boolean) => {
    const time = item.times[0] ?? '09:00';
    run(setDose(data, item, date, time, time, newId, skipped), t('today.noted'));
    if (skipped) setTold(true);
  };
  return (
    <>
      {due.map(({ item, date }) => (
        <div key={item.id} className={cx(css.panel, css.warnPanel)} data-testid="unmarked">
          <h2 className="heading">{item.name}</h2>
          <p>{t('pack.unmarked')}</p>
          <div className={css.links}>
            <Button onClick={() => mark(item, date, false)}>{t('pack.took')}</Button>
            <Button onClick={() => mark(item, date, true)}>{t('pack.not')}</Button>
          </div>
        </div>
      ))}
      {told && <p className={cx(css.panel, css.warnPanel)} role="status">{t('pack.missed')}</p>}
    </>
  );
}

export const PackNotices = () => <Strings need={['mode']}><Unmarked /></Strings>;

export function ExportAgain() {
  return <Strings need={['mode']}><Again /></Strings>;
}

function Again() {
  const { t } = useI18n();
  return <p className="small">{t('pack.again')}</p>;
}
