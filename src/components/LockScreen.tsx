'use client';

import { useEffect, useState } from 'react';
import { useI18n } from '@/i18n';
import { generateRecoveryCode, isValidPin } from '@/lib/crypto';
import { getStore } from '@/lib/useStore';
import css from './app.module.css';
import { CodeStep, PinField } from './CodeStep';
import { Button, Confirm, Field } from './ui';

export function LockScreen() {
  const { t } = useI18n();
  const [pin, setPin] = useState('');
  const [error, setError] = useState<string>();
  const [retryAt, setRetryAt] = useState(0);
  const [now, setNow] = useState(() => Date.now());
  const [busy, setBusy] = useState(false);
  const [view, setView] = useState<'pin' | 'forgot' | 'code'>('pin');
  const [code, setCode] = useState('');
  const [next, setNext] = useState('');
  const [again, setAgain] = useState('');
  const [fresh, setFresh] = useState('');
  const [erasing, setErasing] = useState(false);
  const wait = Math.ceil((retryAt - now) / 1000);

  useEffect(() => {
    if (retryAt <= Date.now()) return;
    const timer = window.setInterval(() => setNow(Date.now()), 500);
    return () => window.clearInterval(timer);
  }, [retryAt]);

  const unlock = async (value: string) => {
    if (!isValidPin(value) || busy) return;
    setBusy(true);
    const result = await getStore().unlock(value);
    if (!result.ok) {
      setNow(Date.now());
      setRetryAt(result.retryAt);
      setError(result.reason === 'wrong' ? t('lock.wrong') : undefined);
      setPin('');
      setBusy(false);
    }
  };

  const chooseCode = () => {
    if (!isValidPin(next)) return setError(t('lock.sixDigits'));
    if (next !== again) return setError(t('lock.mismatch'));
    setError(undefined);
    setFresh(generateRecoveryCode());
    setView('code');
  };

  const recover = async () => {
    setBusy(true);
    const result = await getStore().recover(code, next, fresh);
    if (!result.ok) {
      setBusy(false);
      setError(t('lock.badCode'));
      setView('forgot');
    }
  };

  return (
    <main className={css.blocking}>
      <div className={css.form}>
        <h1 className="title">{t('app.name')}</h1>
        {view === 'pin' && (
          <>
            <p>{t('lock.title')}</p>
            <PinField label={t('lock.pin')} value={pin} error={error}
              onChange={(v) => { setPin(v); if (v.length === 6) void unlock(v); }} />
            {wait > 0 && <p role="status">{t('lock.wait', { seconds: wait })}</p>}
            {busy && <p role="status">{t('lock.working')}</p>}
            <Button variant="primary" wide disabled={!isValidPin(pin) || busy || wait > 0} onClick={() => void unlock(pin)}>
              {t('lock.unlock')}
            </Button>
            <Button variant="plain" onClick={() => { setError(undefined); setView('forgot'); }}>{t('lock.forgot')}</Button>
          </>
        )}
        {view === 'forgot' && (
          <>
            <Field label={t('lock.code')} value={code} maxLength={40} autoComplete="off" autoCapitalize="characters" onChange={(e) => setCode(e.target.value)} />
            <PinField label={t('lock.newPin')} value={next} onChange={setNext} />
            <PinField label={t('lock.repeatPin')} value={again} onChange={setAgain} />
            {error && <p className={css.formError} role="alert">{error}</p>}
            <Button variant="primary" wide disabled={!code || !next || !again} onClick={chooseCode}>{t('action.next')}</Button>
            <Button variant="plain" onClick={() => { setError(undefined); setView('pin'); }}>{t('action.back')}</Button>
            <p className={css.muted}>{t('lock.noCode')}</p>
            <Button variant="warn" wide onClick={() => setErasing(true)}>{t('lock.erase')}</Button>
          </>
        )}
        {view === 'code' && <CodeStep code={fresh} busy={busy} onDone={() => void recover()} onCancel={() => setView('forgot')} />}
      </div>
      {erasing && (
        <Confirm danger title={t('lock.erase')} body={t('lock.eraseAsk')} confirm={t('lock.erase')}
          onClose={() => setErasing(false)} onConfirm={() => void getStore().eraseAll()} />
      )}
    </main>
  );
}
