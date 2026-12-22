'use client';

import { CircleAlert } from 'lucide-react';
import { useState, useSyncExternalStore } from 'react';
import { useI18n } from '@/i18n';
import { cryptoAvailable, generateRecoveryCode, isValidPin } from '@/lib/crypto';
import type { UnlockResult } from '@/lib/store';
import { getStore, useStore } from '@/lib/useStore';
import { useApp } from './AppShell';
import css from './app.module.css';
import { CodeStep, PinField } from './CodeStep';
import { Points } from './Points';
import { Actions, Button, cx, Sheet } from './ui';

function TurnOn({ onClose }: { onClose: () => void }) {
  const { toast } = useApp();
  const { t } = useI18n();
  const [step, setStep] = useState<'limits' | 'pin' | 'code'>('limits');
  const [pin, setPin] = useState('');
  const [again, setAgain] = useState('');
  const [code, setCode] = useState('');
  const [error, setError] = useState<string>();
  const [busy, setBusy] = useState(false);

  const choose = () => {
    if (!isValidPin(pin)) return setError(t('lock.sixDigits'));
    if (pin !== again) return setError(t('lock.mismatch'));
    setError(undefined);
    setCode(generateRecoveryCode());
    setStep('code');
  };
  const enable = async () => {
    setBusy(true);
    try {
      await getStore().enablePin(pin, code);
      toast(t('pin.done'));
    } catch {
      toast(t('pin.failed'));
    }
    onClose();
  };

  return (
    <Sheet title={t('set.pinOn')} onClose={onClose}>
      {step === 'limits' && (
        <>
          <p className={cx(css.panel, css.warnPanel)}>{t('pin.forgetWarning')}</p>
          <Points Icon={CircleAlert} text={[t('pin.limits'), t('set.pinShared')]} />
          <Actions>
            <Button onClick={onClose}>{t('action.cancel')}</Button>
            <Button variant="primary" onClick={() => setStep('pin')}>{t('action.next')}</Button>
          </Actions>
        </>
      )}
      {step === 'pin' && (
        <>
          <PinField label={t('lock.newPin')} value={pin} onChange={setPin} />
          <PinField label={t('lock.repeatPin')} value={again} onChange={setAgain} error={error} />
          <Actions>
            <Button onClick={onClose}>{t('action.cancel')}</Button>
            <Button variant="primary" onClick={choose}>{t('action.next')}</Button>
          </Actions>
        </>
      )}
      {step === 'code' && <CodeStep code={code} busy={busy} onDone={() => void enable()} onCancel={onClose} />}
    </Sheet>
  );
}

/** Change or turn off: both need the current PIN. */
function Current({ mode, onClose }: { mode: 'change' | 'off'; onClose: () => void }) {
  const { toast } = useApp();
  const { t } = useI18n();
  const [current, setCurrent] = useState('');
  const [pin, setPin] = useState('');
  const [again, setAgain] = useState('');
  const [error, setError] = useState<string>();
  const [busy, setBusy] = useState(false);

  const submit = async () => {
    if (mode === 'change') {
      if (!isValidPin(pin)) return setError(t('lock.sixDigits'));
      if (pin !== again) return setError(t('lock.mismatch'));
    }
    setBusy(true);
    try {
      const result: UnlockResult =
        mode === 'change' ? await getStore().changePin(current, pin) : await getStore().disablePin(current);
      if (!result.ok) {
        setBusy(false);
        setCurrent('');
        return setError(
          result.reason === 'wrong'
            ? t('lock.wrong')
            : t('lock.wait', { seconds: Math.ceil((result.retryAt - Date.now()) / 1000) }),
        );
      }
      toast(t(mode === 'change' ? 'pin.changed' : 'pin.off'));
    } catch {
      toast(t('pin.failed'));
    }
    onClose();
  };

  return (
    <Sheet title={t(mode === 'change' ? 'set.pinChange' : 'set.pinOff')} onClose={onClose}>
      <PinField label={t('pin.current')} value={current} onChange={setCurrent} />
      {mode === 'change' && (
        <>
          <PinField label={t('lock.newPin')} value={pin} onChange={setPin} />
          <PinField label={t('lock.repeatPin')} value={again} onChange={setAgain} />
        </>
      )}
      {error && <p className={css.formError} role="alert">{error}</p>}
      {busy && <p role="status">{t('lock.working')}</p>}
      <Actions>
        <Button onClick={onClose}>{t('action.cancel')}</Button>
        <Button variant="primary" disabled={busy || !isValidPin(current)} onClick={() => void submit()}>{t('action.save')}</Button>
      </Actions>
    </Sheet>
  );
}

export function PinSettings() {
  const { pinEnabled } = useStore();
  const { t } = useI18n();
  const [sheet, setSheet] = useState<'on' | 'change' | 'off' | null>(null);
  const available = useSyncExternalStore(() => () => {}, cryptoAvailable, () => true);
  const close = () => setSheet(null);
  return (
    <>
      <p>{pinEnabled ? t('set.pinShared') : t('privacy.open')}</p>
      {pinEnabled ? (
        <>
          <Button onClick={() => setSheet('change')}>{t('set.pinChange')}</Button>
          <Button onClick={() => setSheet('off')}>{t('set.pinOff')}</Button>
        </>
      ) : (
        <>
          <Button disabled={!available} onClick={() => setSheet('on')}>{t('set.pinOn')}</Button>
          {!available && <p className={css.muted}>{t('set.pinUnavailable')}</p>}
        </>
      )}
      {sheet === 'on' && <TurnOn onClose={close} />}
      {(sheet === 'change' || sheet === 'off') && <Current mode={sheet} onClose={close} />}
    </>
  );
}
