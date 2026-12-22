'use client';

/* Records a change, or that something was taken out, with the same Undo as every list row. */
import { useI18n } from '@/i18n';
import { addTick } from '@/lib/daily';
import { formatTime, timeLocal } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { ProductId, RoutineTick } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from '../AppShell';

export function useChange() {
  const { profile, today, run } = useApp();
  const { t, lang } = useI18n();
  return (product: ProductId, out = false, edit?: (tick: RoutineTick) => void) => {
    const data = getStore().getSnapshot().data;
    const item = data.routines.find((r) => r.profileId === profile.id && r.kind === 'change');
    if (!item) return;
    const time = timeLocal();
    const tick: RoutineTick = { id: newId(), profileId: profile.id, itemId: item.id, date: today, time, product, ...(out ? { out } : {}) };
    const name = out ? `${t(`prod.${product}`)}: ${t('prod.out')}` : t(`prod.did.${product}`);
    run(addTick(data, item, tick), t('daily.added', { name, time: formatTime(time, lang) }),
      edit ? [{ label: t('action.edit'), run: () => edit(tick) }] : []);
  };
}
