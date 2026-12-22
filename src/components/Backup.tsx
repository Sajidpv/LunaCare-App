'use client';

/* Making and restoring a backup file. Used by Settings and by onboarding. */
import { Info } from 'lucide-react';
import { useState } from 'react';
import { Points, Steps } from './Points';
import { useI18n } from '@/i18n';
import {
  addAsNewProfiles, backupCounts, backupFileName, createBackup, MAX_BACKUP_BYTES, MIN_PASSPHRASE,
  parseBackup, type ParsedBackup,
} from '@/lib/backup';
import { cryptoAvailable } from '@/lib/crypto';
import { formatDate, todayLocal } from '@/lib/dates';
import { download, holdLock } from '@/lib/device';
import { getStore, useStore } from '@/lib/useStore';
import css from './app.module.css';
import { Button, Confirm, cx, Field, Switch } from './ui';

export function MakeBackup() {
  const { data, prefs } = useStore();
  const { t, lang } = useI18n();
  const [passphrase, setPassphrase] = useState('');
  const canEncrypt = cryptoAvailable();
  const [plain, setPlain] = useState(!canEncrypt);
  const [error, setError] = useState<string>();
  const privateNotes = !prefs.discreet && (data.profiles.some((p) => p.contra) || data.logs.some((l) => l.intimacy || l.sex || l.ec));
  const [status, setStatus] = useState<string>();

  const make = async () => {
    if (!plain && passphrase.length < MIN_PASSPHRASE) return setError(t('backup.short'));
    setError(undefined);
    setStatus(t('lock.working'));
    const exportedAt = new Date().toISOString();
    const file = await createBackup(data, prefs, { exportedAt, ...(plain ? {} : { passphrase }) });
    holdLock();
    download(backupFileName(todayLocal()), file, 'application/json');
    await getStore().setPrefs({ lastBackupAt: exportedAt });
    setPassphrase('');
    setStatus(t('backup.saved'));
  };

  return (
    <>
      <Points Icon={Info} text={t('backup.intro')} />
      {!plain && <Steps items={[t('backup.s1'), t('backup.s2'), t('backup.s3')]} />}
      <p className={css.muted}>
        {prefs.lastBackupAt
          ? t('backup.last', { date: formatDate(todayLocal(new Date(prefs.lastBackupAt)), lang, { day: 'numeric', month: 'long', year: 'numeric' }) })
          : t('backup.never')}
      </p>
      {!plain && (
        <>
          <Field label={t('backup.passphrase')} type="password" autoComplete="off" value={passphrase} error={error} onChange={(e) => setPassphrase(e.target.value)} />
          <p className={css.muted}>{t('backup.passphraseHint')}</p>
        </>
      )}
      <Switch label={t('backup.plain')} checked={plain} onChange={(on) => canEncrypt && setPlain(on)} />
      {plain && <p className={cx(css.panel, css.warnPanel)}>{t('backup.plainWarn')}{privateNotes && ` ${t('backup.plainPrivate')}`}</p>}
      <Button variant="primary" onClick={() => void make()}>{t('backup.make')}</Button>
      {status && <p role="status">{status}</p>}
    </>
  );
}

type Good = Extract<ParsedBackup, { ok: true }>;

export function RestoreBackup() {
  const { data } = useStore();
  const { t } = useI18n();
  const [text, setText] = useState<string>();
  const [passphrase, setPassphrase] = useState('');
  const [needPass, setNeedPass] = useState(false);
  const [parsed, setParsed] = useState<Good>();
  const [message, setMessage] = useState<string>();
  const [asking, setAsking] = useState(false);
  const empty = data.profiles.length === 0;

  const read = async (content: string, secret?: string) => {
    setMessage(t('lock.working'));
    const result = await parseBackup(content, { today: todayLocal(), passphrase: secret });
    setMessage(undefined);
    if (result.ok) return setParsed(result);
    if (result.reason === 'needPassphrase') return setNeedPass(true);
    const key = result.reason === 'wrongPassphrase' ? 'wrong' : result.reason;
    setMessage(t(`backup.${key}`, { field: result.field ?? '' }));
  };

  const choose = async (file: File | undefined) => {
    setParsed(undefined);
    setNeedPass(false);
    setPassphrase('');
    setText(undefined);
    if (!file) return;
    // Checked before reading, so a huge file is never loaded into memory.
    if (file.size > MAX_BACKUP_BYTES) return setMessage(t('backup.tooLarge'));
    const content = await file.text();
    setText(content);
    await read(content);
  };

  const done = (ok: boolean) => {
    if (!ok) return setMessage(t('pin.failed'));
    setParsed(undefined);
    setText(undefined);
    setMessage(t('backup.restored'));
  };

  const replace = async () => {
    if (!parsed) return;
    const { profiles } = parsed.data;
    const active = profiles.find((p) => p.id === parsed.prefs.activeProfileId) ?? profiles[0];
    done(await getStore().replaceAll(parsed.data, {
      ...parsed.prefs,
      onboarded: profiles.length > 0,
      ...(active ? { activeProfileId: active.id } : {}),
    }));
  };
  const add = async () => {
    if (!parsed) return;
    const merged = addAsNewProfiles(data, parsed.data);
    if (!merged) return setMessage(t('backup.tooMany'));
    done(await getStore().replaceAll(merged, getStore().getSnapshot().prefs));
  };

  return (
    <>
      <label className={css.filePick}>
        <strong>{t('backup.choose')}</strong>
        <input type="file" accept=".json,application/json" onClick={holdLock} onChange={(e) => void choose(e.target.files?.[0])} />
      </label>
      {needPass && !parsed && text && (
        <>
          <Field label={t('backup.filePass')} type="password" autoComplete="off" value={passphrase} onChange={(e) => setPassphrase(e.target.value)} />
          <Button disabled={!passphrase} onClick={() => void read(text, passphrase)}>{t('backup.open')}</Button>
        </>
      )}
      {parsed && (
        <>
          <p>{t('backup.counts', backupCounts(parsed.data))}</p>
          {!empty && <p>{t('backup.first')}</p>}
          <Button variant="primary" onClick={() => (empty ? void replace() : setAsking(true))}>{t('backup.replace')}</Button>
          {!empty && <Button onClick={() => void add()}>{t('backup.addNew')}</Button>}
        </>
      )}
      {message && <p role="status">{message}</p>}
      {asking && (
        <Confirm danger title={t('backup.replace')} body={t('backup.replaceAsk')} confirm={t('backup.replace')}
          onClose={() => setAsking(false)} onConfirm={() => { setAsking(false); void replace(); }} />
      )}
    </>
  );
}
