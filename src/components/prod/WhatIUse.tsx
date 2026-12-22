'use client';

/* "What I use": the row, and the sheet with reminders, stock links and dates. */
import { CupSoda, Layers, Pipette, Rows3, Shirt } from 'lucide-react';
import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { timeLocal } from '@/lib/dates';
import { REMIND } from '@/lib/limits';
import { PRODUCTS, type ProductId, type Products, type Profile } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Actions, Button, Choice, DateField, Multi, Select, Sheet, Stepper, Switch } from '../ui';
import { addReminder } from './calendar';

const ICONS = { pad: Layers, cup: CupSoda, tampon: Pipette, cloth: Rows3, underwear: Shirt };

const clean = <T extends object>(o: T): T | undefined => {
  const entries = Object.entries(o).filter(([, v]) => v !== undefined && v !== false);
  return entries.length ? (Object.fromEntries(entries) as T) : undefined;
};

function Edit({ onClose }: { onClose: () => void }) {
  const { data, profile, today, toast } = useApp();
  const { t } = useI18n();
  const [draft, setDraft] = useState<Products>(profile.products ?? { using: [] });
  const supplies = data.items.filter((i) => i.profileId === profile.id && i.kind === 'supply' && !i.archived);
  const linked = data.routines.find((r) => r.profileId === profile.id && r.kind === 'change')?.supplyId ?? '';
  const later = `${Number(today.slice(0, 4)) + 15}${today.slice(4)}`;

  const save = () => {
    const value: Products = {
      using: draft.using,
      ...(draft.adult === undefined ? {} : { adult: draft.adult }),
      ...(clean(draft.remindH ?? {}) ? { remindH: clean(draft.remindH ?? {}) } : {}),
      ...(clean(draft.supply ?? {}) ? { supply: clean(draft.supply ?? {}) } : {}),
      ...(clean(draft.cup ?? {}) ? { cup: clean(draft.cup ?? {}) } : {}),
      ...(draft.washable ? { washable: draft.washable } : {}),
    };
    const next: Profile = { ...profile, products: value };
    void getStore().commit([{ put: { kind: 'profiles', value: next } }]).then((ok) => ok && toast(t('today.noted')));
    onClose();
  };

  const section = (p: ProductId) => {
    const hours = draft.remindH?.[p];
    const setHours = (n: number | undefined) => setDraft({ ...draft, remindH: { ...draft.remindH, [p]: n } });
    const cup = draft.cup ?? {};
    const setCup = (patch: Products['cup']) => setDraft({ ...draft, cup: { ...cup, ...patch } });
    return (
      <details key={p} className={css.details}>
        <summary>{t(`prod.${p}`)}</summary>
        <div className={css.form}>
          <p className={css.muted}>{t(`prod.fact.${p}`)}</p>
          <Switch label={t('prod.remind')} checked={hours !== undefined} onChange={(on) => setHours(on ? (REMIND[p].start ?? 4) : undefined)} />
          {hours !== undefined && (
            <>
              <Stepper label={t('prod.hours')} value={hours} step={1} min={REMIND[p].min} max={REMIND[p].max}
                onChange={(n) => setHours(n ?? REMIND[p].min)} />
              <p className={css.muted}>{t('prod.noAlert')}</p>
              <Button onClick={() => addReminder(profile.id, { date: today, time: timeLocal() }, hours, t('prod.icsTitle'))}>{t('prod.addCal')}</Button>
            </>
          )}
          {(p === 'pad' || p === 'tampon') && !!supplies.length && (
            <Select label={t('prod.stock')} value={draft.supply?.[p] ?? (p === 'pad' ? linked : '')}
              onChange={(id) => setDraft({ ...draft, supply: { ...draft.supply, [p]: id || undefined } })}
              options={[['', t('prod.noStock')], ...supplies.map((i) => [i.id, i.name] as const)]} />
          )}
          {p === 'cup' && (
            <>
              <p>{t('prod.sleep')}</p>
              <DateField label={t('prod.startedOn')} value={cup.startedOn ?? ''} max={today} onChange={(v) => setCup({ startedOn: v || undefined })} />
              <DateField label={t('prod.replace')} value={cup.replaceOn ?? ''} max={later} onChange={(v) => setCup({ replaceOn: v || undefined })} />
              <Switch label={t('prod.askAmount')} checked={!!cup.askAmount} onChange={(askAmount) => setCup({ askAmount })} />
            </>
          )}
          {(p === 'cloth' || p === 'underwear') && (
            <>
              {p === 'cloth' && <p>{t('prod.washed')}</p>}
              <DateField label={t('prod.replace')} value={draft.washable?.[p]?.replaceOn ?? ''} max={later}
                onChange={(v) => setDraft({ ...draft, washable: { ...draft.washable, [p]: v ? { replaceOn: v } : {} } })} />
            </>
          )}
        </div>
      </details>
    );
  };

  return (
    <Sheet title={t('prod.title')} onClose={onClose}>
      <Multi label={t('prod.hint')} value={draft.using}
        onChange={(using) => setDraft({ ...draft, using })}
        options={PRODUCTS.map((p) => {
          const Icon = ICONS[p];
          return [p, <span key={p} className={css.iconText}><Icon size={18} strokeWidth={1.75} aria-hidden />{t(`prod.${p}`)}</span>] as const;
        })} />
      {profile.birthYear === undefined && profile.stage !== 'firstPeriods' && (
        <Choice label={t('prod.adult')} value={draft.adult === undefined ? undefined : draft.adult ? 'yes' : 'no'}
          onChange={(v) => v && setDraft({ ...draft, adult: v === 'yes' })}
          options={[['yes', t('action.yes')], ['no', t('action.no')]]} />
      )}
      {draft.using.map(section)}
      <Actions>
        <Button onClick={onClose}>{t('action.cancel')}</Button>
        <Button variant="primary" onClick={save}>{t('action.save')}</Button>
      </Actions>
    </Sheet>
  );
}

function Row() {
  const { profile } = useApp();
  const { t } = useI18n();
  const [open, setOpen] = useState(false);
  const using = profile.products?.using ?? [];
  return (
    <div className={css.headRow} data-testid="what-i-use">
      <span className={css.grow}>
        {t('prod.title')}
        <span className={css.sub}>{using.length ? using.map((p) => t(`prod.${p}`)).join(', ') : t('prod.none')}</span>
      </span>
      <Button aria-label={`${t('action.edit')}: ${t('prod.title')}`} onClick={() => setOpen(true)}>{t('action.edit')}</Button>
      {open && <Edit onClose={() => setOpen(false)} />}
    </div>
  );
}

export const WhatIUse = () => <Strings need={['prod']}><Row /></Strings>;
