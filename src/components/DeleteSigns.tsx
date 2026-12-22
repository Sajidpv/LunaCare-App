'use client';

import { useI18n } from '@/i18n';
import type { Op } from '@/lib/store';
import { getStore } from '@/lib/useStore';
import { useApp } from './AppShell';
import { Confirm } from './ui';

/**
 * Removes the check-ins and settings. The age answer stays, so deleting never turns a
 * teen profile back into one that is offered weight fields.
 */
export function DeleteSigns({ onClose }: { onClose: () => void }) {
  const { data, profile, toast } = useApp();
  const { t } = useI18n();
  const remove = () => {
    const next = { ...profile };
    if (profile.bodySigns) {
      next.bodySigns = {
        enabled: false, track: [], showWeight: false, showWaist: false, hideFood: false, level: 'beginner',
        ...(profile.bodySigns.adult === undefined ? {} : { adult: profile.bodySigns.adult }),
      };
    }
    const ops: Op[] = data.checkins
      .filter((c) => c.profileId === profile.id)
      .map((c) => ({ remove: { kind: 'checkins', id: c.id } }));
    void getStore().commit([...ops, { put: { kind: 'profiles', value: next } }]);
    toast(t('daily.removed'));
    onClose();
  };
  return (
    <Confirm danger title={t('signs.delete')} body={t('signs.deleteAsk')} confirm={t('action.delete')}
      onClose={onClose} onConfirm={remove} />
  );
}
