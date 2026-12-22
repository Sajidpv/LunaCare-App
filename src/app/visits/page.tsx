'use client';

/* Doctor visits: her own records. The app does not interpret tests or advice. */
import { TopBar } from '@/components/TopBar';
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { AskList, CalendarButton } from '@/components/care';
import { Actions, Button, DateField, Field, Sheet, Switch, TextArea } from '@/components/ui';
import { Strings, useI18n } from '@/i18n';
import { formatDate } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { Op } from '@/lib/store';
import type { Visit } from '@/lib/types';
import { asksFor, linkedPlan, openTests, searchVisits } from '@/lib/visits';
import { LIMITS } from '@/lib/limits';

function VisitSheet({ visit, onClose }: { visit?: Visit; onClose: () => void }) {
  const { data, profile, today, run } = useApp();
  const { t } = useI18n();
  const plan = data.plans.find((p) => p.id === visit?.planId);
  const [date, setDate] = useState(visit?.date ?? today);
  const [doctor, setDoctor] = useState(visit?.doctor ?? '');
  const [place, setPlace] = useState(visit?.place ?? '');
  const [reason, setReason] = useState(visit?.reason ?? '');
  const [said, setSaid] = useState(visit?.said ?? '');
  const [tests, setTests] = useState(visit?.tests ?? []);
  const [next, setNext] = useState(plan?.start ?? '');
  const [moved, setMoved] = useState<string[]>([]);
  const [asking, setAsking] = useState(false);
  const [alsoPlan, setAlsoPlan] = useState(true);
  const mine = data.visits.filter((v) => v.profileId === profile.id);
  const contacts = data.contacts.filter((c) => c.profileId === profile.id);
  const suggest = (values: (string | undefined)[]) => [...new Set(values.filter(Boolean) as string[])];
  const open = asksFor(data, profile.id, 'doctor').filter((a) => !a.done && !moved.includes(a.id));
  const max = `${Number(today.slice(0, 4)) + 5}-12-31`;
  const change = (i: number, patch: Partial<Visit['tests'][number]>) =>
    setTests(tests.map((x, j) => (j === i ? { ...x, ...patch } : x)));

  const save = () => {
    const link = linkedPlan(data.plans, visit?.planId, next ? { date: next, title: t('care.appointment'), profileId: profile.id } : null, newId);
    const value: Visit = {
      id: visit?.id ?? newId(), profileId: profile.id, date,
      tests: tests.filter((x) => x.name.trim()).map((x) => ({ name: x.name.trim(), done: x.done, ...(x.note?.trim() ? { note: x.note.trim() } : {}) })),
      ...(doctor.trim() ? { doctor: doctor.trim() } : {}),
      ...(place.trim() ? { place: place.trim() } : {}),
      ...(reason.trim() ? { reason: reason.trim() } : {}),
      ...(said.trim() ? { said: said.trim() } : {}),
      ...(link.planId ? { planId: link.planId } : {}),
    };
    const asks: Op[] = data.asks.filter((a) => moved.includes(a.id)).map((a) => ({ put: { kind: 'asks', value: { ...a, done: true } } }));
    run([{ put: { kind: 'visits', value } }, ...link.ops, ...asks], t('care.saved'));
    onClose();
  };
  const remove = () => {
    const ops: Op[] = [{ remove: { kind: 'visits', id: visit!.id } }];
    if (plan && alsoPlan) ops.push({ remove: { kind: 'plans', id: plan.id } });
    run(ops, t('care.deleted'));
    onClose();
  };

  return (
    <Sheet title={t('care.visit')} onClose={onClose}>
      <p className={css.muted}>{t('care.for', { name: profile.name })}</p>
      <DateField label={t('care.date')} value={date} max={today} onChange={setDate} />
      <Field label={t('care.doctor')} value={doctor} maxLength={LIMITS.place} list="doctors" onChange={(e) => setDoctor(e.target.value)} />
      <datalist id="doctors">{suggest([...contacts.filter((c) => c.role === 'doctor').map((c) => c.name), ...mine.map((v) => v.doctor)]).map((x) => <option key={x} value={x} />)}</datalist>
      <Field label={t('care.place')} value={place} maxLength={LIMITS.place} list="places" onChange={(e) => setPlace(e.target.value)} />
      <datalist id="places">{suggest([...contacts.filter((c) => c.role === 'hospital' || c.role === 'centre').map((c) => c.name), ...mine.map((v) => v.place)]).map((x) => <option key={x} value={x} />)}</datalist>
      <Field label={t('care.reason')} value={reason} maxLength={LIMITS.reason} onChange={(e) => setReason(e.target.value)} />
      <TextArea label={t('care.said')} value={said} maxLength={LIMITS.note} onChange={setSaid} />
      {open.map((a) => (
        <Button key={a.id} variant="plain" onClick={() => {
          setSaid([said, a.text].filter(Boolean).join('\n').slice(0, LIMITS.note));
          setMoved([...moved, a.id]);
        }}>{t('care.addToSaid', { text: a.text })}</Button>
      ))}
      <h3 className="heading">{t('care.tests')}</h3>
      <p className={css.muted}>{t('care.testHint')}</p>
      {tests.map((test, i) => (
        <div key={i} className={css.stack}>
          <Field label={t('care.testName', { n: i + 1 })} value={test.name} maxLength={LIMITS.tickNote} onChange={(e) => change(i, { name: e.target.value })} />
          <Switch label={t('care.testDone', { n: i + 1 })} checked={test.done} onChange={(done) => change(i, { done })} />
          <Field label={t('care.testNote', { n: i + 1 })} value={test.note ?? ''} maxLength={LIMITS.tickNote} onChange={(e) => change(i, { note: e.target.value })} />
        </div>
      ))}
      {tests.length < LIMITS.tests && <Button onClick={() => setTests([...tests, { name: '', done: false }])}>{t('care.addTest')}</Button>}
      <DateField label={t('care.next')} value={next} max={max} onChange={setNext} />
      {plan && <CalendarButton plan={plan} />}
      <p className={css.muted}>{t('care.noFiles')}</p>
      <Actions>
        {visit ? <Button onClick={() => setAsking(true)}>{t('care.delete')}</Button> : <Button onClick={onClose}>{t('action.close')}</Button>}
        <Button variant="primary" disabled={!date || date > today || (!!next && next > max)} onClick={save}>{t('care.save')}</Button>
      </Actions>
      {asking && (
        <Sheet title={t('care.deleteAsk')} onClose={() => setAsking(false)}>
          {plan && <Switch label={t('care.alsoPlan')} checked={alsoPlan} onChange={setAlsoPlan} />}
          <Actions>
            <Button onClick={() => setAsking(false)}>{t('action.cancel')}</Button>
            <Button variant="warn" onClick={remove}>{t('care.delete')}</Button>
          </Actions>
        </Sheet>
      )}
    </Sheet>
  );
}

function Visits() {
  const { data, profile } = useApp();
  const { t, lang } = useI18n();
  const [editing, setEditing] = useState<Visit | 'new' | null>(() =>
    new URLSearchParams(window.location.search).get('add') ? 'new' : null);
  const [query, setQuery] = useState('');
  const [openOnly, setOpenOnly] = useState(false);
  const mine = data.visits.filter((v) => v.profileId === profile.id);
  const shown = searchVisits(mine, query, openOnly);
  return (
    <>
      <TopBar title={t('care.visits')} />
      <Button variant="primary" wide onClick={() => setEditing('new')}>{t('care.addVisit')}</Button>
      <section className={css.section}>
        <Field label={t('care.search')} type="search" value={query} onChange={(e) => setQuery(e.target.value)} />
        <Switch label={t('care.openOnly')} checked={openOnly} onChange={setOpenOnly} />
        {!mine.length && <p className={css.muted}>{t('care.noVisits')}</p>}
        {!!mine.length && !shown.length && <p className={css.muted} role="status">{t('care.noMatch')}</p>}
        <ul className={css.list}>
          {shown.map((v) => {
            const next = data.plans.find((p) => p.id === v.planId);
            return (
              <li key={v.id}>
                <button type="button" className={css.rowButton} onClick={() => setEditing(v)}>
                  <span className={css.grow}>
                    {formatDate(v.date, lang, { day: 'numeric', month: 'long', year: 'numeric' })}
                    <span className={css.sub}>{[v.doctor, v.place, v.reason].filter(Boolean).join(', ')}</span>
                    {!!openTests(v).length && <span className={css.sub}>{t('care.openCount', { n: openTests(v).length })}</span>}
                    {next && <span className={css.sub}>{t('care.nextValue', { date: formatDate(next.start, lang) })}</span>}
                  </span>
                </button>
              </li>
            );
          })}
        </ul>
      </section>
      <section id="asks" className={css.section}>
        <h2 className="heading">{t('care.asks')}</h2>
        <AskList list="doctor" label={t('care.newAsk')} />
      </section>
      {editing && <VisitSheet visit={editing === 'new' ? undefined : editing} onClose={() => setEditing(null)} />}
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['care']}>
      <Visits />
    </Strings>
  );
}
