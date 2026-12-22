'use client';

/* "Check a date": plans and appointments, checked against the estimate. */
import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { clash, type Clash } from '@/lib/cycle/clash';
import { estimate } from '@/lib/cycle/estimate';
import { formatRange } from '@/lib/dates';
import { nextWords } from '@/lib/nextText';
import { newId } from '@/lib/id';
import type { Plan } from '@/lib/types';
import { LIMITS } from '@/lib/limits';
import { useApp } from './AppShell';
import css from './app.module.css';
import { Safety } from './Safety';
import { Actions, Button, DateField, Field, Sheet } from './ui';

function NoDate() {
  const { t } = useI18n();
  return <p>{t('contra.clash')}</p>;
}

function Answer({ result, start, end, noDate }: { result: Clash; start: string; end: string; noDate?: boolean }) {
  const { today } = useApp();
  const { t, lang } = useI18n();
  if (result.result === 'invalid') return <p>{t(end < today && end >= start ? 'clash.past' : 'clash.order')}</p>;
  const advice =
    result.result === 'likely' || result.result === 'possible' ? 'clash.prepare'
    : result.result === 'unlikely' ? 'clash.spare'
    : 'clash.later';
  // A range that began before today and is a likely overlap can only be the period going on now.
  const current = result.result === 'likely' && !!result.range && result.range.from < today;
  return (
    <div>
      <p><strong>{t(`clash.${result.result}`)}</strong></p>
      {result.range && (
        <p>
          {current
            ? t('clash.current')
            : result.range.center ? t('clash.range', nextWords({ ...result.range, center: result.range.center }, lang)) : formatRange(result.range.from, result.range.to, lang)}
        </p>
      )}
      <p>{t(advice)}</p>
      {noDate && <Strings need={['contra']}><NoDate /></Strings>}
      {result.range && <Safety />}
      {(result.result === 'likely' || result.result === 'possible') && (
        <p className={css.muted}>{t('clash.doctor')}</p>
      )}
    </div>
  );
}

export function PlanSheet({ plan, date, onClose }: { plan?: Plan; date?: string; onClose: () => void }) {
  const { data, profile, today, run } = useApp();
  const { t } = useI18n();
  const [title, setTitle] = useState(plan?.title ?? '');
  const [start, setStart] = useState(plan?.start ?? date ?? '');
  const [end, setEnd] = useState(plan?.end ?? '');
  const pregnant = profile.stage === 'pregnant';
  const max = `${Number(today.slice(0, 4)) + 5}-12-31`;
  const to = end || start;
  const ordered = !!start && to >= start && start <= max && to <= max;
  const periods = data.periods.filter((p) => p.profileId === profile.id);
  const result = ordered && !pregnant ? clash({ start, end: to }, periods, profile, today) : null;

  const save = () => {
    const value: Plan = {
      id: plan?.id ?? newId(), profileId: profile.id, title: title.trim(), start, end: to,
      kind: plan?.kind ?? (pregnant ? 'appointment' : 'plan'),
    };
    run([{ put: { kind: 'plans', value } }], t('today.noted'));
    onClose();
  };

  return (
    <Sheet title={t(pregnant ? 'preg.addAppointment' : 'clash.add')} onClose={onClose}>
      <Field label={t('clash.name')} value={title} maxLength={LIMITS.name} onChange={(e) => setTitle(e.target.value)} />
      <DateField label={t('clash.from')} value={start} max={max} onChange={setStart} />
      <DateField label={t('clash.to')} value={to} min={start || undefined} max={max} onChange={setEnd} />
      <div aria-live="polite">{result && <Answer result={result} start={start} end={to} noDate={result.result === 'noData' && estimate(periods, profile).noDates} />}</div>
      <Actions>
        {plan ? (
          <Button onClick={() => { run([{ remove: { kind: 'plans', id: plan.id } }], t('daily.removed')); onClose(); }}>
            {t('action.delete')}
          </Button>
        ) : (
          <Button onClick={onClose}>{t('action.close')}</Button>
        )}
        <Button variant="primary" disabled={!ordered || !title.trim()} onClick={save}>{t('action.save')}</Button>
      </Actions>
    </Sheet>
  );
}

export function Plans() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const [editing, setEditing] = useState<Plan | 'new' | null>(null);
  const pregnant = profile.stage === 'pregnant';
  const periods = data.periods.filter((p) => p.profileId === profile.id);
  const plans = data.plans
    .filter((p) => p.profileId === profile.id && !p.family && p.end >= today)
    .sort((a, b) => a.start.localeCompare(b.start));
  return (
    <section className={css.section}>
      <h2 className="heading">{t(pregnant ? 'preg.appointments' : 'clash.title')}</h2>
      {!pregnant && <p className={css.muted}>{t('clash.intro')}</p>}
      <ul className={css.list}>
        {plans.map((p) => (
          <li key={p.id}>
            <button type="button" className={css.rowButton} onClick={() => setEditing(p)}>
              <span className={css.grow}>
                {p.title}
                <span className={css.sub}>{formatRange(p.start, p.end, lang)}</span>
                {!pregnant && <strong className="small">{t(`clash.${clash(p, periods, profile, today).result as 'likely'}`)}</strong>}
              </span>
            </button>
          </li>
        ))}
      </ul>
      {!pregnant && plans.length > 0 && <Safety />}
      <Button onClick={() => setEditing('new')}>{t(pregnant ? 'preg.addAppointment' : 'clash.add')}</Button>
      {editing && <PlanSheet plan={editing === 'new' ? undefined : editing} onClose={() => setEditing(null)} />}
    </section>
  );
}
