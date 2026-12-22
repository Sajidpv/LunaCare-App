'use client';

/* Covers everything with an ordinary month calendar: no health content at all. */
import { useEffect, useLayoutEffect, useRef } from 'react';
import { useI18n } from '@/i18n';
import { formatDate, fromDay, toDay, todayLocal, weekday } from '@/lib/dates';
import css from './app.module.css';
import { Button, cx } from './ui';

export function HideCover({ weekStart, onReturn }: { weekStart: 0 | 1; onReturn: () => void }) {
  const { t, lang } = useI18n();
  const ref = useRef<HTMLDialogElement>(null);
  const today = todayLocal();
  const first = `${today.slice(0, 7)}-01`;
  const start = toDay(first) - ((weekday(first) - weekStart + 7) % 7);

  // A modal dialog opened last sits above any sheet that was open.
  useLayoutEffect(() => {
    const dialog = ref.current!;
    dialog.showModal();
    return () => dialog.close();
  }, []);

  const title = t('hide.coverTitle');
  useEffect(() => {
    const before = document.title;
    document.title = title;
    return () => {
      document.title = before;
    };
  }, [title]);

  return (
    <dialog
      ref={ref}
      className={css.cover}
      aria-label={title}
      onCancel={(e) => e.preventDefault()}
      // A browser may force a dialog shut on a second Esc. The cover must not go with it.
      onClose={() => ref.current?.isConnected && !ref.current.open && ref.current.showModal()}
    >
      <div className={css.coverBody}>
        <h1 className={css.coverTitle}>{formatDate(first, lang, { month: 'long', year: 'numeric' })}</h1>
        <div className={css.week}>
          {Array.from({ length: 7 }, (_, i) => (
            <span key={i} className={css.weekday}>
              {formatDate(fromDay(start + i), lang, { weekday: lang === 'ml' ? 'narrow' : 'short' })}
            </span>
          ))}
          {Array.from({ length: 42 }, (_, i) => {
            const date = fromDay(start + i);
            return (
              <span key={date} className={cx(css.coverDay, 'figure', date === today && css.coverToday)}>
                {date.slice(0, 7) === first.slice(0, 7) ? Number(date.slice(8)) : ''}
              </span>
            );
          })}
        </div>
        <Button wide onClick={onReturn}>{t('calendar.today')}</Button>
      </div>
    </dialog>
  );
}
