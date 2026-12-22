'use client';

/* Registers the offline worker. A new version waits until she taps Refresh. */
import { useEffect, useState } from 'react';
import { useI18n } from '@/i18n';
import css from './app.module.css';
import { Button } from './ui';

export function ServiceWorkerUpdate() {
  const { t } = useI18n();
  const [waiting, setWaiting] = useState<ServiceWorker | null>(null);
  const [sheetOpen, setSheetOpen] = useState(false);

  useEffect(() => {
    if (process.env.NODE_ENV !== 'production' || !('serviceWorker' in navigator)) return;
    void navigator.serviceWorker
      .register('/sw.js')
      .then((registration) => {
        // An installed worker is an update only if one is already in charge of this page.
        const check = () => {
          if (registration.waiting && navigator.serviceWorker.controller) setWaiting(registration.waiting);
        };
        check();
        registration.addEventListener('updatefound', () => {
          registration.installing?.addEventListener('statechange', check);
        });
      })
      .catch(() => undefined);
  }, []);

  useEffect(() => {
    if (!waiting) return;
    const look = () => setSheetOpen(!!document.querySelector('dialog[open]'));
    look();
    const timer = window.setInterval(look, 500);
    return () => window.clearInterval(timer);
  }, [waiting]);

  if (!waiting || sheetOpen) return null;
  const refresh = () => {
    navigator.serviceWorker.addEventListener('controllerchange', () => location.reload(), { once: true });
    waiting.postMessage('skipWaiting');
  };
  return (
    <div className={css.update} role="status" data-noprint>
      <span>{t('update.ready')}</span>
      <Button onClick={refresh}>{t('update.refresh')}</Button>
    </div>
  );
}
