'use client';

/* Contacts she types herself, what she told an ASHA, and messages only she sends. */
import { TopBar } from '@/components/TopBar';
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { AskList, CalendarButton } from '@/components/care';
import { ShareSheet } from '@/components/Share';
import { Actions, Button, buttonClass, Choice, Confirm, cx, DateField, Field, Select, Sheet, Switch, TextArea } from '@/components/ui';
import { Strings, useI18n } from '@/i18n';
import { formatDate } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { Op } from '@/lib/store';
import { ASHA_TYPES, CONTACT_ROLES, type AshaEntry, type Contact } from '@/lib/types';
import { asksFor, isPhone, linkedPlan, newestFirst, telHref } from '@/lib/visits';
import { LIMITS } from '@/lib/limits';

function ContactSheet({ contact, onClose }: { contact?: Contact; onClose: () => void }) {
  const { profile, run } = useApp();
  const { t } = useI18n();
  const [role, setRole] = useState<Contact['role']>(contact?.role ?? 'asha');
  const [name, setName] = useState(contact?.name ?? '');
  const [phone, setPhone] = useState(contact?.phone ?? '');
  const [place, setPlace] = useState(contact?.place ?? '');
  const [note, setNote] = useState(contact?.note ?? '');
  const bad = !!phone.trim() && !isPhone(phone.trim());
  const save = () => {
    const value: Contact = {
      id: contact?.id ?? newId(), profileId: profile.id, role, name: name.trim(),
      ...(phone.trim() ? { phone: phone.trim() } : {}),
      ...(place.trim() ? { place: place.trim() } : {}),
      ...(note.trim() ? { note: note.trim() } : {}),
    };
    run([{ put: { kind: 'contacts', value } }], t('care.saved'));
    onClose();
  };
  return (
    <Sheet title={t('care.contact')} onClose={onClose}>
      <Choice label={t('care.role')} value={role} onChange={(v) => v && setRole(v)}
        options={CONTACT_ROLES.map((r) => [r, t(`care.role.${r}`)] as const)} />
      <Field label={t('care.name')} value={name} maxLength={LIMITS.place} onChange={(e) => setName(e.target.value)} />
      <Field label={t('care.phone')} type="tel" autoComplete="off" value={phone} maxLength={20}
        error={bad ? t('care.badPhone') : undefined} onChange={(e) => setPhone(e.target.value)} />
      <Field label={t('care.where')} value={place} maxLength={LIMITS.place} onChange={(e) => setPlace(e.target.value)} />
      <TextArea label={t('care.note')} value={note} maxLength={LIMITS.note} onChange={setNote} />
      <Actions>
        {contact
          ? <Button onClick={() => { run([{ remove: { kind: 'contacts', id: contact.id } }], t('care.deleted')); onClose(); }}>{t('care.delete')}</Button>
          : <Button onClick={onClose}>{t('action.close')}</Button>}
        <Button variant="primary" disabled={!name.trim() || bad} onClick={save}>{t('care.save')}</Button>
      </Actions>
    </Sheet>
  );
}

function LogEntrySheet({ entry, onClose }: { entry?: AshaEntry; onClose: () => void }) {
  const { data, profile, today, run } = useApp();
  const { t } = useI18n();
  const plan = data.plans.find((p) => p.id === entry?.planId);
  const contacts = data.contacts.filter((c) => c.profileId === profile.id);
  const [date, setDate] = useState(entry?.date ?? today);
  const [contactId, setContactId] = useState(entry?.contactId ?? contacts.find((c) => c.role === 'asha')?.id ?? '');
  const [type, setType] = useState<AshaEntry['type']>(entry?.type ?? 'told');
  const [told, setTold] = useState(entry?.told ?? '');
  const [advised, setAdvised] = useState(entry?.advised ?? '');
  const [next, setNext] = useState(plan?.start ?? '');
  const [informed, setInformed] = useState(entry?.informed ?? false);
  const [moved, setMoved] = useState<string[]>([]);
  const open = asksFor(data, profile.id, 'asha').filter((a) => !a.done && !moved.includes(a.id));
  const max = `${Number(today.slice(0, 4)) + 5}-12-31`;
  const save = () => {
    const link = linkedPlan(data.plans, entry?.planId, next ? { date: next, title: t('care.appointment'), profileId: profile.id } : null, newId);
    const value: AshaEntry = {
      id: entry?.id ?? newId(), profileId: profile.id, date, type,
      ...(contacts.some((c) => c.id === contactId) ? { contactId } : {}),
      ...(told.trim() ? { told: told.trim() } : {}),
      ...(advised.trim() ? { advised: advised.trim() } : {}),
      ...(informed ? { informed } : {}),
      ...(link.planId ? { planId: link.planId } : {}),
    };
    const asks: Op[] = data.asks.filter((a) => moved.includes(a.id)).map((a) => ({ remove: { kind: 'asks', id: a.id } }));
    run([{ put: { kind: 'ashaLog', value } }, ...link.ops, ...asks], t('care.saved'));
    onClose();
  };
  return (
    <Sheet title={t('care.log')} onClose={onClose}>
      <DateField label={t('care.date')} value={date} max={today} onChange={setDate} />
      <Select label={t('care.who')} value={contactId} onChange={setContactId}
        options={[['', t('care.nobody')], ...contacts.map((c) => [c.id, c.name] as const)]} />
      <Choice label={t('care.type')} value={type} onChange={(v) => v && setType(v)}
        options={ASHA_TYPES.map((x) => [x, t(`care.type.${x}`)] as const)} />
      <TextArea label={t('care.told')} value={told} maxLength={LIMITS.note} onChange={setTold} />
      {open.map((a) => (
        <Button key={a.id} variant="plain" onClick={() => {
          setTold([told, a.text].filter(Boolean).join('\n').slice(0, LIMITS.note));
          setMoved([...moved, a.id]);
        }}>{t('care.moveToLog', { text: a.text })}</Button>
      ))}
      <TextArea label={t('care.advised')} value={advised} maxLength={LIMITS.note} onChange={setAdvised} />
      <DateField label={t('care.nextDate')} value={next} max={max} onChange={setNext} />
      {plan && <CalendarButton plan={plan} />}
      <Switch label={t('care.informed')} checked={informed} onChange={setInformed} />
      <Actions>
        {entry
          ? <Button onClick={() => {
              run([{ remove: { kind: 'ashaLog', id: entry.id } }, ...linkedPlan(data.plans, entry.planId, null, newId).ops], t('care.deleted'));
              onClose();
            }}>{t('care.delete')}</Button>
          : <Button onClick={onClose}>{t('action.close')}</Button>}
        <Button variant="primary" disabled={!date || date > today || (!!next && next > max)} onClick={save}>{t('care.save')}</Button>
      </Actions>
    </Sheet>
  );
}

/** Choose, then see and edit the exact text. Nothing is preselected, sent or logged by itself. */
function Message({ contact, onClose }: { contact: Contact; onClose: () => void }) {
  const { data, profile, today, run } = useApp();
  const { t } = useI18n();
  const items = asksFor(data, profile.id, 'asha').filter((a) => !a.done);
  const [ticked, setTicked] = useState<string[]>([]);
  const [step, setStep] = useState<'pick' | 'share' | 'ask'>('pick');
  const [used, setUsed] = useState(false);
  const chosen = items.filter((a) => ticked.includes(a.id)).map((a) => a.text);
  const text = [t('care.message', { name: contact.name, me: profile.name }), ...chosen].join('\n');
  if (step === 'share') {
    return <ShareSheet initial={text} onUsed={() => setUsed(true)} onClose={() => (used ? setStep('ask') : onClose())} />;
  }
  if (step === 'ask') {
    return (
      <Sheet title={t('care.didSend')} onClose={onClose}>
        <Actions>
          <Button onClick={onClose}>{t('care.no')}</Button>
          <Button variant="primary" onClick={() => {
            run([{ put: { kind: 'ashaLog', value: { id: newId(), profileId: profile.id, date: today, contactId: contact.id, type: 'told', ...(chosen.length ? { told: chosen.join('\n') } : {}) } } }], t('care.saved'));
            onClose();
          }}>{t('care.addLog')}</Button>
        </Actions>
      </Sheet>
    );
  }
  return (
    <Sheet title={t('care.prepare')} onClose={onClose}>
      <p>{t('care.to')}: {contact.name}</p>
      {!!items.length && <p>{t('care.pickItems')}</p>}
      <div>
        {items.map((a) => (
          <Switch key={a.id} label={a.text} checked={ticked.includes(a.id)}
            onChange={(on) => setTicked(on ? [...ticked, a.id] : ticked.filter((x) => x !== a.id))} />
        ))}
      </div>
      <Button variant="primary" onClick={() => setStep('share')}>{t('care.next2')}</Button>
    </Sheet>
  );
}

function Contacts() {
  const { data, profile, run } = useApp();
  const { t, lang } = useI18n();
  const [editing, setEditing] = useState<Contact | 'new' | null>(null);
  const [logging, setLogging] = useState<AshaEntry | 'new' | null>(null);
  const [messaging, setMessaging] = useState<Contact | null>(null);
  const [help, setHelp] = useState(false);
  const [copying, setCopying] = useState<Contact | null>(null);
  const mine = data.contacts.filter((c) => c.profileId === profile.id);
  const others = data.contacts.filter(
    (c) => c.profileId !== profile.id && !mine.some((m) => m.name === c.name && m.phone === c.phone));
  const log = newestFirst(data.ashaLog.filter((a) => a.profileId === profile.id));

  return (
    <>
      <TopBar title={t('care.contacts')} />
      <p><strong>{t('care.notEmergency')}</strong></p>
      <Actions>
        <a href="tel:108" className={buttonClass()}>108</a>
        <a href="tel:112" className={buttonClass()}>112</a>
      </Actions>
      <p className={cx(css.section, css.muted)}>{t('care.privacy')}</p>
      <section className={css.section}>
        {!mine.length && <p className={css.muted}>{t('care.noContacts')}</p>}
        <ul className={css.list}>
          {mine.map((c) => (
            <li key={c.id} className={css.stack} data-contact>
              <button type="button" className={css.rowButton} onClick={() => setEditing(c)}>
                <span className={css.grow}>
                  {c.name}
                  <span className={css.sub}>{[t(`care.role.${c.role}`), c.phone, c.place, c.note].filter(Boolean).join(', ')}</span>
                </span>
              </button>
              <div className={css.links}>
                {c.phone && <a href={telHref(c.phone)} className={buttonClass()}>{t('care.call', { name: c.name })}</a>}
                <Button onClick={() => setMessaging(c)}>{t('care.prepare')}</Button>
                {(c.role === 'asha' || c.role === 'jphn') && <Button variant="plain" onClick={() => setHelp(true)}>{t('care.helpTitle')}</Button>}
              </div>
            </li>
          ))}
        </ul>
        <Button variant="primary" wide onClick={() => setEditing('new')}>{t('care.addContact')}</Button>
        {!mine.some((c) => c.role === 'asha') && <Button variant="plain" onClick={() => setHelp(true)}>{t('care.helpTitle')}</Button>}
        {!!others.length && (
          <>
            <h2 className="heading">{t('care.copyFrom')}</h2>
            {others.map((c) => (
              <Button key={c.id} onClick={() => setCopying(c)}>
                {t('care.copyOne', { name: c.name, from: data.profiles.find((p) => p.id === c.profileId)?.name ?? '' })}
              </Button>
            ))}
          </>
        )}
      </section>
      <section className={css.section}>
        <h2 className="heading">{t('care.toTell')}</h2>
        <AskList list="asha" label={t('care.newTell')} />
      </section>
      <section className={css.section}>
        <h2 className="heading">{t('care.log')}</h2>
        {!log.length && <p className={css.muted}>{t('care.noLog')}</p>}
        <ul className={css.list}>
          {log.map((e) => (
            <li key={e.id}>
              <button type="button" className={css.rowButton} onClick={() => setLogging(e)}>
                <span className={css.grow}>
                  {formatDate(e.date, lang)}, {t(`care.type.${e.type}`)}
                  <span className={css.sub}>{[mine.find((c) => c.id === e.contactId)?.name, e.told, e.advised, e.informed && t('care.informed')].filter(Boolean).join(', ')}</span>
                </span>
              </button>
            </li>
          ))}
        </ul>
        <Button onClick={() => setLogging('new')}>{t('care.addLog')}</Button>
      </section>
      {editing && <ContactSheet contact={editing === 'new' ? undefined : editing} onClose={() => setEditing(null)} />}
      {logging && <LogEntrySheet entry={logging === 'new' ? undefined : logging} onClose={() => setLogging(null)} />}
      {messaging && <Message contact={messaging} onClose={() => setMessaging(null)} />}
      {copying && (
        <Confirm title={t('care.copyFrom')} body={`${copying.name} ${copying.phone ?? ''}`} confirm={t('care.add')} onClose={() => setCopying(null)}
          onConfirm={() => {
            run([{ put: { kind: 'contacts', value: { ...copying, id: newId(), profileId: profile.id } } }], t('care.saved'));
            setCopying(null);
          }} />
      )}
      {help && (
        <Sheet title={t('care.helpTitle')} onClose={() => setHelp(false)}>
          <p>{t('care.help')}</p>
          <p>{t('care.jphn')}</p>
          <p><strong>{t('care.notEmergency')}</strong></p>
        </Sheet>
      )}
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['care', 'extra']}>
      <Contacts />
    </Strings>
  );
}
