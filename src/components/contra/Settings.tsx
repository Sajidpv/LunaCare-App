'use client';

/* Small pieces for Settings and Kit: deleting sex notes, the PIN question, a pack as a method. */
import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { adultGate, hasSexNotes, setMethod, withoutSexNotes } from '@/lib/contra';
import { currentUse, PILLS } from '@/lib/cycle/method';
import { newId } from '@/lib/id';
import type { Op } from '@/lib/store';
import { useApp } from '../AppShell';
import { Actions, Button, Confirm, Sheet } from '../ui';
import { PinAsk, save } from './Pin';

function Delete() {
  const { data, profile, run } = useApp();
  const { t } = useI18n();
  const [asking, setAsking] = useState(false);
  const mine = data.logs.filter((l) => l.profileId === profile.id);
  if (!hasSexNotes(mine)) return null;
  const remove = () => {
    const ops: Op[] = mine.filter((l) => hasSexNotes([l])).map((l) => ({ put: { kind: 'logs', value: withoutSexNotes(l) } }));
    run(ops, t('daily.removed'));
  };
  return (
    <>
      <Button variant="plain" onClick={() => setAsking(true)}>{t('sex.delete')}</Button>
      {asking && (
        <Confirm danger title={t('sex.delete')} body={t('sex.deleteAsk')} confirm={t('action.delete')}
          onClose={() => setAsking(false)} onConfirm={() => { setAsking(false); remove(); }} />
      )}
    </>
  );
}

export const SexSettings = () => <Strings need={['contra']}><Delete /></Strings>;

export const PinAskSheet = (props: { onClose: () => void }) => <Strings need={['contra']}><PinAsk {...props} /></Strings>;

/** After a contraception pill pack is saved: which pill it is. Never chosen for her. */
function Pack({ itemId, start, onClose }: { itemId: string; start: string; onClose: () => void }) {
  const { profile, today } = useApp();
  const { t } = useI18n();
  const use = currentUse(profile);
  // Under 18, or age not known: only the old question, and no method record.
  if (adultGate(profile, today) !== 'ok') {
    return (
      <Confirm title={t('pack.title')} body={t('pack.hormonal')} confirm={t('action.yes')} onClose={onClose}
        onConfirm={() => { save({ ...profile, hormonal: true }); onClose(); }} />
    );
  }
  return (
    <Sheet title={t('contra.which')} onClose={onClose}>
      <p>{t('contra.fromPack')}</p>
      {use && <p className="small">{t('contra.changeNote')}</p>}
      <Actions>
        {PILLS.map((method) => (
          <Button key={method} onClick={() => {
            save(setMethod(profile, { id: newId(), method, start, itemIds: [itemId] }));
            onClose();
          }}>{t(`contra.m.${method}`)}</Button>
        ))}
        <Button variant="plain" onClick={onClose}>{t('ec.notNow')}</Button>
      </Actions>
    </Sheet>
  );
}

export const PackMethod = (props: { itemId: string; start: string; onClose: () => void }) =>
  <Strings need={['contra', 'mode']}><Pack {...props} /></Strings>;
