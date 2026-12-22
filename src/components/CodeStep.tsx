'use client';

/* Shows a recovery code once and asks for its last group, before anything is changed. */
import { useState } from 'react';
import { Points } from './Points';
import { useI18n } from '@/i18n';
import { formatRecoveryCode, normalizeRecoveryCode } from '@/lib/crypto';
import css from './app.module.css';
import { Actions, Button, Field } from './ui';

export function CodeStep(props: { code: string; busy: boolean; onDone: () => void; onCancel: () => void }) {
  const { t } = useI18n();
  const [typed, setTyped] = useState('');
  const [error, setError] = useState(false);
  const done = () => {
    if (normalizeRecoveryCode(typed) !== props.code.slice(-4)) return setError(true);
    props.onDone();
  };
  return (
    <>
      <h3 className="heading">{t('code.title')}</h3>
      <Points text={t('code.keep')} />
      <p className={css.code} data-testid="recovery-code">{formatRecoveryCode(props.code)}</p>
      <Field
        label={t('code.confirm')}
        value={typed}
        maxLength={8}
        autoComplete="off"
        autoCapitalize="characters"
        error={error ? t('code.mismatch') : undefined}
        onChange={(e) => setTyped(e.target.value)}
      />
      {props.busy && <p role="status">{t('lock.working')}</p>}
      <Actions>
        <Button onClick={props.onCancel} disabled={props.busy}>{t('action.cancel')}</Button>
        <Button variant="primary" onClick={done} disabled={props.busy}>{t('code.done')}</Button>
      </Actions>
    </>
  );
}

export function PinField(props: { label: string; value: string; error?: string; onChange: (v: string) => void }) {
  return (
    <Field
      label={props.label}
      type="password"
      inputMode="numeric"
      autoComplete="off"
      maxLength={6}
      value={props.value}
      error={props.error}
      onChange={(e) => props.onChange(e.target.value.replace(/\D/g, ''))}
    />
  );
}
