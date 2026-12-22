'use client';

import Link from 'next/link';

import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { isMinor } from '@/lib/age';
import { isTeen } from '@/lib/bodysigns';
import { formatDate } from '@/lib/dates';
import { bodyGate } from '@/lib/gates';
import { FLOWS, MUCUS, type ISODate } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { LIMITS } from '@/lib/limits';
import { useApp } from './AppShell';
import { Actions, Button, Choice, Confirm, Field, Multi, Sheet, Switch, TextArea, buttonClass } from './ui';
import { energyOptions, moodOptions, painOptions } from './Faces';
import { useDayLog } from './useDayLog';
import { SymptomField } from './mode/Symptoms';
import { Effects, SexFields, SexOffer, type SexValue } from './contra/SexFields';
import { currentUse } from '@/lib/cycle/method';
import { setMethod } from '@/lib/contra';
import { newId } from '@/lib/id';

// Waking temperatures keep two decimals: the usual rise is very small.
const toF = (c: number, basal?: boolean) => Math.round((c * 9 / 5 + 32) * (basal ? 100 : 10)) / (basal ? 100 : 10);
const fromF = (f: number) => Math.round(((f - 32) * 5 / 9) * 100) / 100;

function Form({ date, onClose }: { date: ISODate; onClose: () => void }) {
  const { data, profile, prefs, today } = useApp();
  const { t, lang } = useI18n();
  const saved = data.logs.find((l) => l.profileId === profile.id && l.date === date);
  const fahrenheit = prefs.tempUnit === 'F';

  const [flow, setFlow] = useState(saved?.flow);
  const [soaking, setSoaking] = useState(saved?.soaking ?? false);
  const [pain, setPain] = useState(saved?.pain);
  const [symptoms, setSymptoms] = useState(saved?.symptoms ?? []);
  const [moods, setMoods] = useState(saved?.moods ?? []);
  const [sexNotes, setSexNotes] = useState<SexValue>({ intimacy: saved?.intimacy, sex: saved?.sex, ec: saved?.ec });
  const [effects, setEffects] = useState(saved?.effects ?? []);
  const [askIud, setAskIud] = useState(false);
  const [leave, setLeave] = useState(saved?.leave);
  const [energy, setEnergy] = useState(saved?.energy);
  const [custom, setCustom] = useState(saved?.custom ?? []);
  const [own, setOwn] = useState('');
  const ownList = [...new Set([...(profile.customSymptoms ?? []), ...custom])];
  // Her word is kept with the profile, so it is one tap next time.
  const addOwn = (word = own) => {
    const name = word.trim();
    if (!name) return;
    if (!custom.includes(name)) setCustom([...custom, name]);
    if (!ownList.includes(name)) {
      void getStore().commit([{ put: { kind: 'profiles', value: { ...profile, customSymptoms: [...ownList, name] } } }]);
    }
    setOwn('');
  };
  const [mucus, setMucus] = useState(saved?.mucus);
  const [basal, setBasal] = useState(saved?.basal ?? false);
  const [note, setNote] = useState(saved?.note ?? '');
  const [sleep, setSleep] = useState(saved?.sleepH?.toString() ?? '');
  const [temp, setTemp] = useState(
    saved?.tempC === undefined ? '' : String(fahrenheit ? toF(saved.tempC, saved.basal) : saved.tempC),
  );
  const [weight, setWeight] = useState(saved?.weightKg?.toString() ?? '');
  const [errors, setErrors] = useState<Record<string, string>>({});
  const method = currentUse(profile);
  // Copper IUD used as emergency contraception can become her method.
  const after = () => {
    if (showIntimacy && sexNotes.ec === 'iud' && saved?.ec !== 'iud' && method?.method !== 'copper') setAskIud(true);
    else onClose();
  };
  const { write, dialogs } = useDayLog(date, after);

  const showWeight = !isTeen(profile, today) && profile.stage !== 'pregnant';
  const private_ = !prefs.discreet && profile.stage !== 'firstPeriods' && !isMinor(profile, today);
  const showIntimacy = private_ && profile.showIntimacy;
  const showEffects = private_ && profile.stage === 'cycling' && !!method && !!profile.contra?.show;
  const tempRange = fahrenheit ? [93.2, 109.4] : LIMITS.tempC;

  const showMucus = !!profile.bodyNotes?.mucus && bodyGate(profile, today);
  const showBasal = !!profile.bodyNotes?.basal && bodyGate(profile, today);
  const peri = !!profile.peri?.on && profile.stage === 'cycling';

  const symptomFields = (
    <>
      <SymptomField value={symptoms} onChange={setSymptoms} custom={custom} setCustom={setCustom} ownList={ownList} addOwn={addOwn} intimacy={showIntimacy} />
      {!!ownList.length && (
        <Multi label={t('log.ownList')} value={custom} onChange={setCustom} options={ownList.map((s) => [s, s] as const)} />
      )}
      <Field label={t('log.own')} value={own} maxLength={LIMITS.name} onChange={(e) => setOwn(e.target.value)} />
      <Button onClick={() => addOwn()} disabled={!own.trim() || ownList.length >= 20}>{t('log.ownAdd')}</Button>
    </>
  );
  const moodField = <Multi label={t('log.mood')} value={moods} onChange={setMoods} options={moodOptions(t)} />;
  const sleepField = <Field label={t('log.sleep')} inputMode="decimal" value={sleep} error={errors.sleep} onChange={(e) => setSleep(e.target.value)} />;

  const submit = () => {
    const bad: Record<string, string> = {};
    const read = (key: string, value: string, [min, max]: readonly number[]) => {
      if (value.trim() === '') return undefined;
      const n = Number(value);
      if (!Number.isFinite(n) || n < min || n > max) bad[key] = t('log.range', { min, max });
      return n;
    };
    const sleepH = read('sleep', sleep, LIMITS.sleepH);
    const t1 = read('temp', temp, tempRange);
    const weightKg = read('weight', weight, LIMITS.weightKg);
    setErrors(bad);
    if (Object.keys(bad).length) return;
    // After the emergency pill this cycle says nothing about her usual one.
    if (showIntimacy && sexNotes.ec === 'pill') {
      const current = data.periods.filter((p) => p.profileId === profile.id && p.start <= date).sort((a, b) => a.start.localeCompare(b.start)).at(-1);
      if (current && !current.excludeCycle) void getStore().commit([{ put: { kind: 'periods', value: { ...current, excludeCycle: true } } }]);
    }
    write({
      flow,
      soaking: soaking || undefined,
      pain,
      symptoms,
      moods,
      sleepH,
      tempC: t1 === undefined ? undefined : fahrenheit ? fromF(t1) : t1,
      ...(showWeight ? { weightKg } : {}),
      ...(showIntimacy ? {
        // Withdrawal alone is not protection.
        intimacy: method?.method === 'withdrawal' && sexNotes.sex?.by?.join() === 'method' ? 'unprotected' as const : sexNotes.intimacy,
        sex: sexNotes.sex,
        ec: sexNotes.ec,
      } : {}),
      ...(showEffects ? { effects: effects.length ? effects : undefined } : {}),
      leave,
      energy,
      custom: custom.length ? custom : undefined,
      note: note.trim() || undefined,
      ...(showMucus ? { mucus } : {}),
      ...(showBasal ? { basal: (basal && t1 !== undefined) || undefined } : {}),
    });
  };

  return (
    <Sheet title={t('log.title', { date: formatDate(date, lang) })} onClose={onClose}>
      {/* Perimenopause notes ask the symptoms, sleep and mood first. */}
      {peri && <>{symptomFields}{sleepField}{moodField}</>}
      <Choice label={t('log.flow')} clearable value={flow} onChange={setFlow}
        options={FLOWS.map((f) => [f, t(`flow.${f}`)] as const)} />
      <Switch label={t(profile.products?.using.includes('cup') ? 'log.soakingCup' : 'log.soaking')} checked={soaking} onChange={setSoaking} />
      <Choice label={t('log.pain')} clearable value={pain} onChange={setPain} options={painOptions(t)} />
      <Choice label={t('log.energy')} clearable value={energy} onChange={setEnergy} options={energyOptions(t)} />
      {!peri && <>{symptomFields}{moodField}{sleepField}</>}
      {showMucus && (
        <>
          <Choice label={t('body.mucus')} hint={t('body.caution')} clearable value={mucus} onChange={setMucus}
            options={MUCUS.map((m) => [m, t(`mucus.${m}`)] as const)} />
          <p className="small">{t('body.discharge')}</p>
        </>
      )}
      <Field label={t('log.temp', { unit: prefs.tempUnit })} inputMode="decimal" value={temp} error={errors.temp} onChange={(e) => setTemp(e.target.value)} />
      {showBasal && <Switch label={t('body.basal')} hint={t('body.caution')} checked={basal} onChange={setBasal} />}
      {showWeight && (
        <Field label={t('log.weight')} inputMode="decimal" value={weight} error={errors.weight} onChange={(e) => setWeight(e.target.value)} />
      )}
      {showIntimacy && <SexFields value={sexNotes} onChange={setSexNotes} />}
      {private_ && <SexOffer />}
      {showEffects && <Effects value={effects} onChange={setEffects} symptoms={symptoms} onSymptoms={setSymptoms} />}
      <Choice label={t('log.leave')} clearable value={leave} onChange={setLeave}
        options={(['half', 'full'] as const).map((l) => [l, t(`leave.${l}`)] as const)} />
      <TextArea label={t('log.note')} value={note} maxLength={LIMITS.note} onChange={setNote} />
      <Link href="/visits/" className={buttonClass('plain')}>{t('log.asks')}</Link>
      <Actions>
        <Button onClick={onClose}>{t('action.close')}</Button>
        <Button variant="primary" onClick={submit}>{t('action.save')}</Button>
      </Actions>
      {dialogs}
      {askIud && (
        <Confirm title={t('ec.iud')} body={t('ec.saveIud')} confirm={t('action.yes')} onClose={() => { setAskIud(false); onClose(); }}
          onConfirm={() => {
            void getStore().commit([{ put: { kind: 'profiles', value: setMethod(profile, { id: newId(), method: 'copper', start: date }) } }]);
            onClose();
          }} />
      )}
    </Sheet>
  );
}

export const LogSheet = (props: { date: ISODate; onClose: () => void }) => (
  <Strings need={['mode', 'sym', 'contra']}><Form {...props} /></Strings>
);
