'use client';

import { useI18n } from '@/i18n';
import type { RoutineItem } from '@/lib/types';
import { useApp } from './AppShell';

export function useItemName() {
  const { t } = useI18n();
  const using = useApp().profile.products?.using ?? [];
  return (item?: RoutineItem) => {
    if (!item) return t('daily.custom');
    if (item.name) return item.name;
    // The change row uses the words of what she uses.
    if (item.kind === 'change' && using.length) return using.length > 1 ? t('prod.changed') : t(`prod.did.${using[0]}`);
    return t(`daily.${item.kind}`);
  };
}
