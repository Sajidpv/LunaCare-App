'use client';

/* Settings → Contraception: the method she uses, its dates, and what is always shown with it. */
import { useState } from 'react';
import { Strings, useI18n, type Key } from '@/i18n';
import { adultGate, afterSex, contraDates, methodLine, missedPill, setMethod, stopMethod, updateUse, withContra, worryApplies } from '@/lib/contra';
import { methodState, packOf, PILLS, shotDue } from '@/lib/cycle/method';
import { addDays, addMonths, formatDate, weekday } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { Op } from '@/lib/store';
import { METHODS, type KitItem, type MethodId, type MethodUse } from '@/lib/types';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { TopBar } from '../TopBar';
import { Actions, Button, Choice, cx, DateField, Select, Sheet, Switch } from '../ui';
import { markPinAsked, PinAsk, save, usePinAsk } from './Pin';
import { Worried } from './Worried';

/** Always on the method page, not only once something is logged. */
function info(use: MethodUse): Key[] {
  switch (use.method) {
    case 'copper': return ['contra.info.copper', ...(use.afterBirth ? ['contra.info.ppiucd' as const] : [])];
    case 'ius': return ['contra.info.ius'];
    case 'implant': return ['contra.info.implant'];
    case 'injection': return ['contra.info.injection'];
    case 'pillCombined': return ['contra.info.combined'];
    case 'patch': return ['contra.info.patch', 'contra.info.changeLate', 'contra.info.combined'];
    case 'ring': return ['contra.info.ring', 'contra.info.changeLate', 'contra.info.combined'];
    case 'pillPop': return ['contra.info.pop'];
    case 'chhaya': return ['contra.info.chhaya', 'contra.info.chhayaDose', 'contra.info.chhayaLate'];
    case 'sterilF': return ['contra.info.sterilF'];
    case 'sterilM': return ['contra.info.sterilM'];
    case 'lam': return ['contra.info.lam'];
    case 'fertilityAware': return ['contra.faNote'];
    default: return [];
  }
}

function urgent(method: MethodId): Key[] {
  switch (method) {
    case 'copper':
    case 'ius': return ['contra.urgent.iud', 'contra.urgent.strings', 'contra.urgent.outside'];
    case 'implant':
    case 'sterilF':
    case 'sterilM': return ['contra.urgent.outside'];
    case 'pillCombined':
    case 'pillUnsure':
    case 'patch':
    case 'ring': return ['contra.urgent.leg'];
    default: return [];
  }
}

const AFTER: Partial<Record<MethodId, Key>> = {
  condom: 'contra.after.condom', pillCombined: 'contra.after.pillCombined', patch: 'contra.after.pillCombined',
  ring: 'contra.after.pillCombined', pillPop: 'contra.after.pillPop', pillUnsure: 'contra.after.pillPop',
  chhaya: 'contra.after.chhaya', injection: 'contra.after.injection', implant: 'contra.after.implant',
  ius: 'contra.after.ius', copper: 'contra.after.ius', sterilF: 'contra.after.ster', sterilM: 'contra.after.ster',
};

function Picker({ onClose, onSaved }: { onClose: () => void; onSaved: () => void }) {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const askPin = usePinAsk();
  const packs = data.items.filter((i) => i.profileId === profile.id && i.when === 'pack' && !i.archived);
  const [method, setId] = useState<MethodId | ''>('');
  const [start, setStart] = useState(today);
  const [kind, setKind] = useState<NonNullable<MethodUse['kind']>>();
  const [shot, setShot] = useState('');
  const [due, setDue] = useState('');
  const [replaceBy, setReplaceBy] = useState<string>();
  const [afterBirth, setAfterBirth] = useState(false);
  const [birth, setBirth] = useState('');
  const ahead = `${Number(today.slice(0, 4)) + 15}-12-31`;
  // In the order of the names in her language: no method is put first as better.
  const options = METHODS.map((m) => [m, t(`contra.m.${m}`)] as const).sort((a, b) => a[1].localeCompare(b[1], lang));

  const copperKind = kind === 'cu375' ? 'cu375' : 'cu380a';
  const prefill = !start ? ''
    : method === 'implant' ? addMonths(start, 36)
    : method === 'copper' ? addMonths(start, copperKind === 'cu375' ? 60 : 120)
    : '';
  const replace = replaceBy ?? prefill;
  const dated = method === 'implant' || method === 'ius' || method === 'copper';
  const valid = !!method && !!start && start <= today && (method !== 'ius' || !!replace) && (!replace || replace <= ahead) &&
    (!due || due <= ahead) && (!shot || shot <= today) && (!birth || birth <= today) && (method !== 'lam' || !!birth);

  const submit = () => {
    if (!method) return;
    const use: MethodUse = { id: newId(), method, start };
    if (method === 'injection') {
      if (kind === 'antara') use.kind = 'antara';
      use.shots = [shot || start];
      if (due) use.due = due;
    }
    if (method === 'copper') {
      use.kind = copperKind;
      if (afterBirth) use.afterBirth = true;
    }
    if (dated && replace) use.replaceBy = replace;
    if (method === 'lam') use.birth = birth;
    if (PILLS.includes(method) && packs[0]) use.itemIds = [packs[0].id];
    const next = setMethod(profile, use);
    if (askPin(profile)) {
      save(markPinAsked(next));
      onSaved();
    } else save(next);
    onClose();
  };

  return (
    <Sheet title={t('contra.which')} onClose={onClose}>
      <Select label={t('contra.method')} value={method} options={[['', '—'], ...options]}
        onChange={(v) => { setId(v as MethodId); setKind(undefined); setReplaceBy(undefined); }} />
      <DateField label={t('contra.start')} value={start} max={today} onChange={setStart} />
      {method === 'injection' && (
        <>
          <Choice label={t('contra.brand')} value={kind === 'antara' ? 'antara' : 'other'} onChange={(v) => setKind(v === 'antara' ? 'antara' : undefined)}
            options={[['antara', t('contra.antara')], ['other', t('contra.otherBrand')]]} />
          <DateField label={t('contra.lastShot')} value={shot || start} max={today} onChange={setShot} />
          <DateField label={t('contra.nextShot')} value={due} max={ahead} onChange={setDue} />
        </>
      )}
      {method === 'copper' && (
        <>
          <Choice label={t('contra.type')} value={copperKind} onChange={(v) => { setKind(v); setReplaceBy(undefined); }}
            options={[['cu380a', t('contra.cu380a')], ['cu375', t('contra.cu375')]]} />
          <Switch label={t('contra.afterBirth')} checked={afterBirth} onChange={setAfterBirth} />
        </>
      )}
      {dated && <DateField label={t('contra.replaceBy')} value={replace} max={ahead} onChange={setReplaceBy} />}
      {method === 'lam' && <DateField label={t('contra.birth')} value={birth} max={today} onChange={setBirth} />}
      <p className="small">{t('contra.changeNote')}</p>
      <Actions>
        <Button onClick={onClose}>{t('action.close')}</Button>
        <Button variant="primary" disabled={!valid} onClick={submit}>{t('action.save')}</Button>
      </Actions>
    </Sheet>
  );
}

function Current() {
  const { data, profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const periods = data.periods.filter((p) => p.profileId === profile.id);
  const items = data.items.filter((i) => i.profileId === profile.id);
  const now = methodState(profile, periods, today, items);
  if (!now) return <p>{profile.hormonal ? t('contra.which') : t('contra.m.none')}</p>;
  const { use, state } = now;
  const line = methodLine(use, state);
  const date = (d: string) => formatDate(d, lang, { day: 'numeric', month: 'long', year: 'numeric' });
  const set = (patch: Partial<MethodUse>) => save(updateUse(profile, { ...use, ...patch }));
  const missed = missedPill(data, profile, today);

  // Chhaya: twice a week for three months, then weekly on the first of those days.
  const addChhaya = () => {
    const weekly = addMonths(use.start, 3);
    const day = weekday(use.start);
    const item = (from: string, days: number[], end?: string): KitItem => ({
      id: newId(), profileId: profile.id, kind: 'medicine', name: 'Chhaya', times: ['09:00'], when: 'weekdays',
      days, start: from, for: 'contraception', ...(end ? { end } : {}),
    });
    const made = [item(use.start, [day, (day + 3) % 7].sort(), addDays(weekly, -1)), item(weekly, [day])];
    const ops: Op[] = made.map((value) => ({ put: { kind: 'items', value } }));
    ops.push({ put: { kind: 'profiles', value: updateUse(profile, { ...use, itemIds: made.map((i) => i.id) }) } });
    run(ops, t('today.noted'));
  };

  return (
    <>
      <h2 className="heading">{t(`contra.m.${use.method}`)}</h2>
      <p className={css.muted}>{t('contra.since', { date: date(use.start) })}</p>
      {use.method === 'injection' && <p>{t('contra.shotDue', { date: date(shotDue(use)) })}</p>}
      {contraDates(use, today).filter((d) => d.what !== 'shot' && d.what !== 'semenLate').map((d) => (
        <p key={`${d.what} ${d.date}`}>{t('contra.due', { what: t(`contra.what.${d.what}`), date: date(d.date) })}</p>
      ))}
      {missed
        ? <p><strong>{t(use.method === 'chhaya' ? 'contra.chhayaMissed' : 'contra.missed')}</strong> {use.method !== 'chhaya' && t('pack.missed')}</p>
        : line && <p><strong>{t(line.key, { n: line.n ?? 0 })}</strong></p>}
      {info(use).map((key) => <p key={key}>{t(key)}</p>)}
      {urgent(use.method).length > 0 && (
        <section className={cx(css.panel, css.warnPanel)} data-testid="urgent">
          <h3 className="heading">{t('contra.urgent')}</h3>
          {urgent(use.method).map((key) => <p key={key}>{t(key)}</p>)}
        </section>
      )}
      {AFTER[use.method] && <p className="small">{t(AFTER[use.method]!)}</p>}

      {use.method === 'injection' && (
        <Button onClick={() => {
          const next = { ...use, shots: [...(use.shots ?? []).filter((s) => s !== today), today].slice(-80) };
          delete next.due;
          save(updateUse(profile, next));
        }}>{t('contra.shotToday')}</Button>
      )}
      {(use.method === 'copper' || use.method === 'sterilF') && !use.checked && today >= addDays(use.start, 7) && (
        <Button onClick={() => set({ checked: today })}>{t('contra.checkDone')}</Button>
      )}
      {(use.method === 'sterilF' || use.method === 'sterilM') && (
        <Switch label={t('contra.confirmed')} checked={!!use.confirmed} onChange={(on) => set({ confirmed: on ? today : undefined })} />
      )}
      {(use.method === 'copper' || use.method === 'ius') && !(use.afterBirth && today < addDays(use.start, 42)) && (
        <Switch label={t('contra.remindStrings')} checked={!!use.strings} onChange={(on) => set({ strings: on || undefined })} />
      )}
      {use.method === 'lam' && !use.checked && <Button onClick={() => set({ checked: today })}>{t('contra.lamNot')}</Button>}
      {PILLS.includes(use.method) && !packOf(use, items) && !items.some((i) => i.when === 'pack' && !i.archived) && <p>{t('contra.kit')}</p>}
      {use.method === 'chhaya' && !items.some((i) => use.itemIds?.includes(i.id) && !i.archived) && (
        <Button onClick={addChhaya}>{t('contra.chhayaAdd')}</Button>
      )}
    </>
  );
}

function Method() {
  const { data, profile, prefs, today } = useApp();
  const { t, lang } = useI18n();
  const [picking, setPicking] = useState(false);
  const [pin, setPin] = useState(false);
  const [worried, setWorried] = useState(false);
  const askPin = usePinAsk();
  const gate = adultGate(profile, today);
  const contra = profile.contra;
  const periods = data.periods.filter((p) => p.profileId === profile.id);
  const now = methodState(profile, periods, today);
  const past = (contra?.uses ?? []).filter((u) => u !== now?.use).slice().reverse();
  const set = (patch: Parameters<typeof withContra>[1]) => save(withContra(profile, patch));
  const top = <TopBar title={t('contra.title')} parent="/settings/" />;

  const only = (key: Key) => <>{top}<p className={css.section}>{t(key)}</p></>;
  if (prefs.discreet) return only('contra.hidden');
  if (gate === 'hidden') return only('contra.adults');
  if (profile.stage === 'pregnant') {
    const last = contra?.uses.at(-1)?.method;
    return (
      <>
        {only('contra.paused')}
        {last && ['implant', 'ius', 'copper', 'sterilF', 'sterilM'].includes(last) && <p className={cx(css.panel, css.alert)}>{t('flag.device')}</p>}
      </>
    );
  }
  if (gate === 'ask') {
    return (
      <>
        {top}
        <section className={css.section}>
          <p>{t('sex.adultAsk')}</p>
          <Actions>
            <Button onClick={() => set({ adult: false })}>{t('action.no')}</Button>
            <Button variant="primary" onClick={() => set({ adult: true })}>{t('action.yes')}</Button>
          </Actions>
        </section>
      </>
    );
  }

  return (
    <>
      {top}
      <section className={cx(css.section, css.form)} data-testid="method">
        <Current />
        <Button variant="primary" onClick={() => setPicking(true)}>{t(now ? 'contra.change' : 'contra.choose')}</Button>
        {now && <Button variant="plain" onClick={() => save(stopMethod(profile, today))}>{t('contra.stop')}</Button>}
        <p className={css.muted}>{t('contra.never100')}</p>
      </section>

      {worryApplies(profile, now, today) && (
        <section className={css.section}>
          <Button wide onClick={() => setWorried(true)}>{t('ec.row')}</Button>
          <p className="small">{t('contra.info.ecPill')}</p>
        </section>
      )}

      <section className={cx(css.section, css.form)}>
        {now && <Switch label={t('contra.show')} checked={!!contra?.show} onChange={(show) => set({ show })} />}
        <Switch label={t('sex.show')} checked={profile.showIntimacy} onChange={(on) => {
          const next = { ...profile, showIntimacy: on };
          if (on && askPin(profile)) {
            save(markPinAsked(next));
            setPin(true);
          } else save(next);
        }} />
        {profile.showIntimacy && <Switch label={t('contra.onCalendar')} checked={!!contra?.onCalendar} onChange={(onCalendar) => set({ onCalendar })} />}
        <Switch label={t('contra.trying')} checked={!!contra?.trying} onChange={(trying) => set({ trying })} />
      </section>

      {past.length > 0 && (
        <section className={css.section}>
          <h2 className="heading">{t('contra.past')}</h2>
          <ul className={css.list}>
            {past.map((u) => (
              <li key={u.id} className={css.row}>
                <span className={css.grow}>
                  {t(`contra.m.${u.method}`)}
                  <span className={css.sub}>{[formatDate(u.start, lang, { month: 'short', year: 'numeric' }), u.end && formatDate(u.end, lang, { month: 'short', year: 'numeric' })].filter(Boolean).join(' – ')}</span>
                </span>
              </li>
            ))}
          </ul>
        </section>
      )}
      {picking && <Picker onClose={() => setPicking(false)} onSaved={() => setPin(true)} />}
      {pin && <PinAsk onClose={() => setPin(false)} />}
      {worried && <Worried after={afterSex(data, profile, today)} onClose={() => setWorried(false)} />}
    </>
  );
}

export const MethodPage = () => <Strings need={['mode', 'sym']}><Method /></Strings>;
