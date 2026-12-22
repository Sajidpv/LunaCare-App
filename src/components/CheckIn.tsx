'use client';

/*
 * The check-in button near the top of Today. Its sheet may open by itself once a day, and
 * never over a warning.
 */
import { ChevronRight, CircleCheck, ClipboardList } from 'lucide-react';
import { useEffect, useState } from 'react';
import { useI18n } from '@/i18n';
import { checkIn } from '@/lib/checkin';
import { timeLocal, todayLocal } from '@/lib/dates';
import { inside } from '@/lib/products';
import { health } from '@/lib/health';
import { getStore } from '@/lib/useStore';
import { useApp } from './AppShell';
import css from './app.module.css';
import { CheckInSheet, LogSheet } from './lazy';
import { Button } from './ui';

export function CheckIn() {
  const { data, prefs, profile, today } = useApp();
  const { t } = useI18n();
  const [open, setOpen] = useState<{ auto: boolean; first: boolean } | null>(null);
  const [more, setMore] = useState(false);
  const { left, total } = checkIn(data, profile, today);

  // Decided once, when Today is shown: never because of something typed afterwards.
  useEffect(() => {
    const now = getStore().getSnapshot().data;
    const offer =
      prefs.checkInAuto !== false && !prefs.discreet &&
      profile.dismissed.checkin !== today &&
      // Not on the day the profile was made, straight after the welcome screens.
      todayLocal(new Date(profile.createdAt)) < today &&
      !checkIn(now, profile, today).started &&
      // Nothing may cover a doctor or danger notice she has not dismissed.
      !health(now, profile, today).reasons.some((r) => profile.dismissed[`flag:${r.id}`] === undefined) &&
      !inside(now, profile, today, timeLocal())?.over &&
      !document.querySelector('dialog[open]');
    if (!offer) return;
    // After the screen is drawn.
    const frame = requestAnimationFrame(() => {
      setOpen({ auto: true, first: profile.dismissed.checkin === undefined });
      void getStore().commit([
        { put: { kind: 'profiles', value: { ...profile, dismissed: { ...profile.dismissed, checkin: today } } } },
      ]);
    });
    return () => cancelAnimationFrame(frame);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [today]);

  const Icon = left ? ClipboardList : CircleCheck;
  return (
    <>
      <Button wide className={css.checkIn} onClick={() => setOpen({ auto: false, first: false })}>
        <Icon size={22} strokeWidth={1.75} aria-hidden />
        <span className={css.grow}>{left ? t('checkin.button', { left, total }) : t('checkin.done')}</span>
        <ChevronRight size={22} strokeWidth={1.75} aria-hidden />
      </Button>
      {open && <CheckInSheet {...open} onClose={() => setOpen(null)} onMore={() => { setOpen(null); setMore(true); }} />}
      {more && <LogSheet date={today} onClose={() => setMore(false)} />}
    </>
  );
}
