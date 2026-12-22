/* The schedule and notes of a medicine as short phrases. */
import type { useI18n, Lang } from '@/i18n';
import { formatDate } from '@/lib/dates';
import type { KitItem } from '@/lib/types';

export function medicineDetail(item: KitItem, t: ReturnType<typeof useI18n>['t'], lang: Lang): string[] {
  const weekday = (d: number) => formatDate(`2026-11-0${d + 1}`, lang, { weekday: 'short' });
  const schedule =
    item.when === 'weekdays' ? (item.days ?? []).map(weekday).join(' ')
    : item.when === 'interval' ? t('med.everyN', { n: item.every ?? 2 })
    : item.when === 'period' || item.when === 'asNeeded' || item.when === 'pack' ? t(`med.s.${item.when}`)
    : t('med.s.daily');
  return [
    schedule,
    item.food ? t(`med.${item.food}`) : '',
    item.for ? t('med.sumFor', { what: (item.for === 'other' && item.forText) || t(`med.for.${item.for}`) }) : '',
    item.prescriber ? t('med.sumBy', { who: item.prescriber }) : '',
    item.start ? t('med.from', { date: formatDate(item.start, lang) }) : '',
    item.end ? t('med.until', { date: formatDate(item.end, lang) }) : '',
  ].filter(Boolean);
}
