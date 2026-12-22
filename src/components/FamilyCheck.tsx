'use client';

/* "Family check": one event, and what each person may need for it. Hidden in discreet mode. */
import { useState } from 'react';
import { useI18n } from '@/i18n';
import { formatRange } from '@/lib/dates';
import { familyCheck, type FamilyRow } from '@/lib/family';
import { nextWords } from '@/lib/nextText';
import { newId } from '@/lib/id';
import type { Plan } from '@/lib/types';
import { LIMITS } from '@/lib/limits';
import { useApp } from './AppShell';
import css from './app.module.css';
import { useOutlookText } from './outlookText';
import { Safety } from './Safety';
import { ShareSheet } from './Share';
import { Actions, Button, DateField, Field, Sheet } from './ui';

function useRowText() {
  const { t, lang } = useI18n();
  const outlookText = useOutlookText();
  return (row: FamilyRow): string[] => {
    if (row.kind === 'pregnant') return [t('family.noPeriod')];
    if (row.kind === 'first') return [outlookText(row.outlook), ...(row.carry ? [t('family.carry')] : [])];
    const { result, range } = row.clash;
    if (result === 'invalid') return [];
    return [
      t(`clash.${result}`),
      ...(range ? [range.center ? t('clash.range', nextWords({ ...range, center: range.center }, lang)) : formatRange(range.from, range.to, lang)] : []),
      ...(row.pack ? [t(`family.pack.${row.pack}`)] : []),
    ];
  };
}

function EventSheet({ event, onClose }: { event?: Plan; onClose: () => void }) {
  const { data, profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const rowText = useRowText();
  const [title, setTitle] = useState(event?.title ?? '');
  const [start, setStart] = useState(event?.start ?? '');
  const [end, setEnd] = useState(event?.end ?? '');
  const [sharing, setSharing] = useState(false);
  const max = `${Number(today.slice(0, 4)) + 5}-12-31`;
  const to = end || start;
  const ordered = !!start && to >= start && to >= today && to <= max;
  const rows = ordered ? familyCheck(data, { start, end: to }, today) : [];

  const save = () => {
    const value: Plan = {
      id: event?.id ?? newId(), profileId: event?.profileId ?? profile.id,
      title: title.trim(), start, end: to, kind: 'plan', family: true,
    };
    run([{ put: { kind: 'plans', value } }], t('today.noted'));
    onClose();
  };
  const shared = () => [
    `${title.trim() || t('family.check')}, ${formatRange(start, to, lang)}`,
    ...rows.map((r) => `${r.profile.name}: ${rowText(r).join('. ')}`),
    t('estimate.safety'),
  ].join('\n');

  if (sharing) return <ShareSheet initial={shared()} note={t('family.shareNote')} onClose={() => setSharing(false)} />;
  return (
    <Sheet title={t('family.check')} onClose={onClose}>
      <Field label={t('family.event')} value={title} maxLength={LIMITS.name} onChange={(e) => setTitle(e.target.value)} />
      <DateField label={t('clash.from')} value={start} max={max} onChange={setStart} />
      <DateField label={t('clash.to')} value={to} min={start || undefined} max={max} onChange={setEnd} />
      <div aria-live="polite">
        {!!start && !ordered && <p>{t(to < start ? 'clash.order' : 'clash.past')}</p>}
        {ordered && (
          <>
            <ul className={css.list} data-testid="family-results">
              {rows.map((r) => (
                <li key={r.profile.id} className={css.row}>
                  <span className={css.grow}>
                    <strong>{r.profile.name}</strong>
                    {rowText(r).map((line) => <span key={line} className={css.sub}>{line}</span>)}
                  </span>
                </li>
              ))}
            </ul>
            <Safety text={t('estimate.safety')} />
          </>
        )}
      </div>
      <Actions>
        {event ? (
          <Button onClick={() => { run([{ remove: { kind: 'plans', id: event.id } }], t('daily.removed')); onClose(); }}>
            {t('action.delete')}
          </Button>
        ) : (
          <Button onClick={onClose}>{t('action.close')}</Button>
        )}
        <Button disabled={!ordered} onClick={() => setSharing(true)}>{t('family.share')}</Button>
        <Button variant="primary" disabled={!ordered || !title.trim()} onClick={save}>{t('action.save')}</Button>
      </Actions>
    </Sheet>
  );
}

export function FamilyCheck() {
  const { data, prefs, today } = useApp();
  const { t, lang } = useI18n();
  const [editing, setEditing] = useState<Plan | 'new' | null>(null);
  if (prefs.discreet || data.profiles.length < 2) return null;
  const events = data.plans.filter((p) => p.family && p.end >= today).sort((a, b) => a.start.localeCompare(b.start));
  return (
    <section className={css.section}>
      <h2 className="heading">{t('family.check')}</h2>
      <p className={css.muted}>{t('family.intro')}</p>
      <ul className={css.list}>
        {events.map((p) => {
          const rows = familyCheck(data, p, today);
          const need = rows.filter((r) => (r.kind === 'clash' && r.pack) || (r.kind === 'first' && r.carry));
          return (
            <li key={p.id}>
              <button type="button" className={css.rowButton} onClick={() => setEditing(p)}>
                <span className={css.grow}>
                  {p.title}
                  <span className={css.sub}>{formatRange(p.start, p.end, lang)}</span>
                  <strong className="small">
                    {need.length ? t('family.needs', { names: need.map((r) => r.profile.name).join(', ') }) : t('family.needsNone')}
                  </strong>
                </span>
              </button>
            </li>
          );
        })}
      </ul>
      {events.length > 0 && <Safety text={t('estimate.safety')} />}
      <Button onClick={() => setEditing('new')}>{t('family.add')}</Button>
      {editing && <EventSheet event={editing === 'new' ? undefined : editing} onClose={() => setEditing(null)} />}
    </section>
  );
}
