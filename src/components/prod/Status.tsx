'use client';

/*
 * The overdue notice for a cup or tampon, which can only be answered, not dismissed, and
 * otherwise the line saying when she last changed.
 */
import { useEffect, useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { isPeriodDay } from '@/lib/daily';
import { formatTime, timeLocal } from '@/lib/dates';
import { changes, inside, minutesSince } from '@/lib/products';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Button, cx } from '../ui';
import { addReminder } from './calendar';
import { useChange } from './useChange';

function Line() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const change = useChange();
  const [now, setNow] = useState(() => timeLocal());
  useEffect(() => {
    const timer = window.setInterval(() => setNow(timeLocal()), 30_000);
    return () => window.clearInterval(timer);
  }, []);
  if (profile.stage === 'pregnant') return null;
  // A tick saved a moment ago may be later than the last reading of the clock.
  const clock = [now, timeLocal()].sort()[1];
  const held = inside(data, profile, today, clock);
  const last = changes(data, profile.id)[0];
  const ago = last ? minutesSince(last, today, clock) : -1;
  const hours = held ? Math.floor(held.minutes / 60) : 0;

  if (held?.over) {
    const { product } = held;
    return (
      <div className={cx(css.panel, css.warnPanel)} role="alert" data-testid="overdue">
        <p><strong>{t(`prod.over.${product}`, { n: hours })}</strong></p>
        <div className={css.links}>
          {product === 'cup' && <Button onClick={() => change('cup')}>{t('prod.emptied')}</Button>}
          <Button onClick={() => change(product, true)}>{t('prod.out')}</Button>
          <Button variant="plain" onClick={() => change(product, true)}>{t('prod.forgot')}</Button>
        </div>
      </div>
    );
  }
  if (!last || ago < 0 || ago >= 48 * 60 || (!held && !isPeriodDay(data, profile, today, today))) return null;
  const what = !last.product ? t('prod.changed') : last.out ? `${t(`prod.${last.product}`)}: ${t('prod.out')}` : t(`prod.did.${last.product}`);
  const h = Math.floor(ago / 60);
  const every = last.product && !last.out ? profile.products?.remindH?.[last.product] : undefined;
  return (
    <div className={css.panel} data-testid="change-status">
      <p>{t(h ? 'prod.last' : 'prod.lastNow', { what, n: h, time: formatTime(last.time, lang) })}</p>
      {(held || every) && (
        <div className={css.links}>
          {held && <Button onClick={() => change(held.product, true)}>{t('prod.takeOut', { name: t(`prod.${held.product}`) })}</Button>}
          {every && <Button variant="plain" onClick={() => addReminder(profile.id, last, every, t('prod.icsTitle'))}>{t('prod.addCal')}</Button>}
        </div>
      )}
    </div>
  );
}

export const ProductStatus = () => <Strings need={['prod']}><Line /></Strings>;
