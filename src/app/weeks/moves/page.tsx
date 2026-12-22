'use client';

/* A note of what she felt, never a test. No goal, chart or comparison. */
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { CallButtons, PregPage, Title, usePregnancy } from '@/components/preg/common';
import { Actions, Button, cx, Field } from '@/components/ui';
import { useI18n } from '@/i18n';
import { formatDate, formatTime, timeLocal } from '@/lib/dates';
import { newId } from '@/lib/id';
import { afterFinish, afterQuestion, movementStage, type Usual } from '@/lib/pregnancy/movements';
import type { MovementNote } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { LIMITS } from '@/lib/limits';

type Step = 'home' | 'ask' | 'counter' | 'saved' | 'contact';

/** Each tap is saved at once, so a reload or a lock loses nothing. */
const put = (value: MovementNote) => void getStore().commit([{ put: { kind: 'movements', value } }]);

function Moves() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const stage = movementStage(usePregnancy()?.ageDays);
  const [step, setStep] = useState<Step>('home');
  const [session, setSession] = useState<{ id: string; date: string; time: string; from: number; taps: number }>();
  const [note, setNote] = useState('');
  const history = data.movements
    .filter((m) => m.profileId === profile.id)
    .sort((a, b) => b.date.localeCompare(a.date) || b.time.localeCompare(a.time));

  const record = (taps: number) => {
    const s = session!;
    setSession({ ...s, taps });
    if (!taps) return void getStore().commit([{ remove: { kind: 'movements', id: s.id } }]);
    const minutes = Math.min(1440, Math.max(0, Math.round((Date.now() - s.from) / 60_000)));
    put({ id: s.id, profileId: profile.id, date: s.date, time: s.time, minutes, taps });
  };
  const answer = (usual: Usual) => {
    const next = afterQuestion(usual);
    if (next === 'counter') {
      setSession({ id: newId(), date: today, time: timeLocal(), from: Date.now(), taps: 0 });
      setNote('');
    }
    setStep(next);
  };
  const finish = () => {
    const next = afterFinish(session!.taps);
    if (next === 'saved') record(session!.taps);
    setStep(next);
  };
  const saveNote = () => {
    const saved = getStore().getSnapshot().data.movements.find((m) => m.id === session!.id);
    if (saved && note.trim()) put({ ...saved, note: note.trim() });
    setStep('home');
  };

  if (stage === 'early') return <p className={css.section}>{t('pg.movesEarly')}</p>;
  if (step === 'contact') {
    return (
      <div className={cx(css.section, css.stack)} role="alert" data-testid="contact-now">
        <p className="statement">{t('pg.contactNow')}</p>
        <p>{t('pg.contactBody')}</p>
        <CallButtons />
        <Button onClick={() => setStep('home')}>{t('pg.back')}</Button>
      </div>
    );
  }
  return (
    <>
      <div className={cx(css.section, css.stack)}>
        {stage === 'unknown' && <p>{t('pg.movesNoDates')}</p>}
        <Button wide className={css.redEdge} onClick={() => setStep('contact')}>{t('pg.less')}</Button>
        {stage === 'counting' && step === 'home' && (
          <Button variant="primary" wide onClick={() => setStep('ask')}>{t('pg.startCount')}</Button>
        )}
        {stage === 'counting' && step === 'ask' && (
          <>
            <h2 className="heading">{t('pg.usual')}</h2>
            <Actions>
              <Button onClick={() => answer('yes')}>{t('pg.yes')}</Button>
              <Button onClick={() => answer('no')}>{t('pg.no')}</Button>
              <Button onClick={() => answer('unsure')}>{t('pg.unsure')}</Button>
            </Actions>
          </>
        )}
        {stage === 'counting' && step === 'counter' && session && (
          <>
            <p><strong>{t('pg.countLine')}</strong></p>
            <Button variant="primary" wide className={css.big} onClick={() => record(Math.min(999, session.taps + 1))}>{t('pg.felt')}</Button>
            <p aria-live="polite">{t('pg.taps', { n: session.taps })}. {t('pg.started', { time: formatTime(session.time, lang) })}</p>
            <Actions>
              <Button disabled={!session.taps} onClick={() => record(session.taps - 1)}>{t('pg.undo')}</Button>
              <Button onClick={finish}>{t('pg.finish')}</Button>
            </Actions>
          </>
        )}
        {step === 'saved' && (
          <>
            <p role="status"><strong>{t('pg.saved')}</strong></p>
            <Field label={t('pg.note')} value={note} maxLength={LIMITS.tickNote} onChange={(e) => setNote(e.target.value)} />
            <Button onClick={saveNote}>{t('pg.saveNote')}</Button>
          </>
        )}
      </div>
      <p className={css.section}>{t('pg.learn')}</p>
      {!!history.length && (
        <section className={css.section}>
          <h2 className="heading">{t('pg.history')}</h2>
          <ul className={css.list}>
            {history.map((m) => (
              <li key={m.id} className={css.row}>
                <span className={css.grow}>
                  {formatDate(m.date, lang)}
                  <span className={css.sub}>{t('pg.historyRow', { time: formatTime(m.time, lang), min: m.minutes, n: m.taps })}</span>
                  {m.note && <span className={css.sub}>{m.note}</span>}
                </span>
              </li>
            ))}
          </ul>
        </section>
      )}
    </>
  );
}

export default function Page() {
  return <PregPage title={<Title id="pg.moves" />}><Moves /></PregPage>;
}
