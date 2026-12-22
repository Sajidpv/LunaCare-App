'use client';

/* Shared by the visits and contacts screens. */
import { useI18n } from '@/i18n';
import { download, holdLock } from '@/lib/device';
import { buildIcs, planEvent } from '@/lib/ics';
import { newId } from '@/lib/id';
import type { Plan } from '@/lib/types';
import { LIMITS } from '@/lib/limits';
import { useApp } from './AppShell';
import css from './app.module.css';
import { Button, Field, Switch } from './ui';

export function CalendarButton({ plan }: { plan: Plan }) {
  const { t } = useI18n();
  return (
    <Button onClick={() => {
      holdLock();
      // The title never names the doctor or the reason.
      download('lunacare-reminders.ics', buildIcs([planEvent(plan, t('care.reminder'))], new Date()), 'text/calendar');
    }}>{t('care.toCalendar')}</Button>
  );
}

/** A tick list she writes herself: questions for the doctor, or things to tell the ASHA. */
export function AskList({ list, label }: { list: 'doctor' | 'asha'; label: string }) {
  const { data, profile, run } = useApp();
  const { t } = useI18n();
  const items = data.asks.filter((a) => a.profileId === profile.id && a.list === list).sort((a, b) => a.order - b.order);
  return (
    <>
      <div>
        {items.map((a) => (
          <div key={a.id} className={css.headRow}>
            <div className={css.grow}>
              <Switch label={a.text} checked={a.done}
                onChange={(done) => run([{ put: { kind: 'asks', value: { ...a, done } } }], t('care.saved'))} />
            </div>
            <Button variant="plain" aria-label={`${t('care.delete')}: ${a.text}`}
              onClick={() => run([{ remove: { kind: 'asks', id: a.id } }], t('care.deleted'))}>{t('care.delete')}</Button>
          </div>
        ))}
      </div>
      <form
        className={css.stack}
        onSubmit={(e) => {
          e.preventDefault();
          const input = e.currentTarget.elements.namedItem('ask') as HTMLInputElement;
          const text = input.value.trim();
          if (!text) return;
          const order = Math.min(10_000, (items.at(-1)?.order ?? 0) + 1);
          run([{ put: { kind: 'asks', value: { id: newId(), profileId: profile.id, list, text, done: false, order } } }], t('care.saved'));
          input.value = '';
        }}
      >
        <Field name="ask" label={label} maxLength={LIMITS.tickNote} autoComplete="off" />
        <Button type="submit">{t('care.add')}</Button>
      </form>
    </>
  );
}
