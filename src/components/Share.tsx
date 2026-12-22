'use client';

/* Nothing leaves without a tap, and she sees and can edit the exact text first. */
import { useState, useSyncExternalStore } from 'react';
import { useI18n } from '@/i18n';
import { holdLock } from '@/lib/device';
import { nextWords } from '@/lib/nextText';
import { useApp } from './AppShell';
import { useSafety } from './Safety';
import { Actions, Button, Sheet, TextArea } from './ui';

export function ShareDates({ window: next }: { window: { center: string; from: string; to: string } }) {
  const { prefs } = useApp();
  const { t, lang } = useI18n();
  const [open, setOpen] = useState(false);
  const safety = useSafety();
  return (
    <>
      <Button onClick={() => setOpen(true)}>{t('share.button')}</Button>
      {open && (
        <ShareSheet
          initial={`${t(prefs.discreet ? 'share.textDiscreet' : 'share.text', nextWords(next, lang))}\n${safety}`}
          onClose={() => setOpen(false)}
        />
      )}
    </>
  );
}

export function ShareSheet({ initial, note, onClose, onUsed }: { initial: string; note?: string; onClose: () => void; onUsed?: () => void }) {
  const { t } = useI18n();
  const [text, setText] = useState(initial);
  const [copied, setCopied] = useState(false);
  const canShare = useSyncExternalStore(() => () => {}, () => !!navigator.share, () => false);
  return (
    <Sheet title={t('share.title')} onClose={onClose}>
      {note && <p>{note}</p>}
      <TextArea label={t('share.preview')} value={text} maxLength={2000} onChange={(v) => { setText(v); setCopied(false); }} />
      {copied && <p role="status">{t('share.copied')}</p>}
      <Actions>
        {canShare && (
          <Button variant="primary" onClick={() => { onUsed?.(); holdLock(); void navigator.share({ text }).catch(() => undefined); }}>
            {t('share.system')}
          </Button>
        )}
        {/* The app link, not wa.me, so health text never sits in a web address. */}
        <Button onClick={() => { onUsed?.(); holdLock(); window.location.href = `whatsapp://send?text=${encodeURIComponent(text)}`; }}>
          {t('share.whatsapp')}
        </Button>
        <Button onClick={() => { onUsed?.(); void navigator.clipboard?.writeText(text).then(() => setCopied(true)).catch(() => undefined); }}>
          {t('share.copy')}
        </Button>
      </Actions>
    </Sheet>
  );
}
