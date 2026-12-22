'use client';

/* Today: the method line, its due dates, and what follows an unprotected day. */
import { ChevronRight } from 'lucide-react';
import Link from 'next/link';
import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { adultGate, afterSex, contraDates, methodLine, missedPill, worryApplies } from '@/lib/contra';
import { currentUse, methodState } from '@/lib/cycle/method';
import { diffDays, formatDate } from '@/lib/dates';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Button, cx } from '../ui';
import { save } from './Pin';
import { Worried } from './Worried';

function Cards() {
  const { data, profile, prefs, today } = useApp();
  const { t, lang } = useI18n();
  const [worried, setWorried] = useState(false);
  const periods = data.periods.filter((p) => p.profileId === profile.id);
  const items = data.items.filter((i) => i.profileId === profile.id);
  const now = methodState(profile, periods, today, items);
  const gate = adultGate(profile, today);
  if (profile.stage !== 'cycling' || gate === 'hidden') return null;

  const dismiss = (id: string, signature: string) =>
    save({ ...profile, dismissed: { ...profile.dismissed, [id]: signature } });
  const due = contraDates(now?.use, today).filter((d) => today >= d.from && today <= d.to && profile.dismissed[`due:${d.what}`] !== d.signature);
  const rows = due.map((d) => (
    <div key={`${d.what} ${d.date}`} className={cx(css.panel, css.warnPanel, css.above)} data-testid="due">
      <p>{prefs.discreet ? t('contra.due') : t('contra.due', { what: t(`contra.what.${d.what}`), date: formatDate(d.date, lang) })}</p>
      <Button variant="plain" onClick={() => dismiss(`due:${d.what}`, d.signature)}>{t('action.dismiss')}</Button>
    </div>
  ));
  // Discreet mode shows that a date is due, and nothing about what it is.
  if (prefs.discreet) return <>{rows}</>;

  const show = !!profile.contra?.show && !!now;
  const line = show ? methodLine(now.use, now.state) : undefined;
  const missed = show && missedPill(data, profile, today);
  const after = gate === 'ok' || profile.showIntimacy ? afterSex(data, profile, today) : undefined;
  const event = after?.since ?? (missed || undefined);
  const row = !!event && worryApplies(profile, now, today) && diffDays(today, event) <= 7 && profile.dismissed.ec !== event;
  const test = !!after && !profile.contra?.trying && today >= after.testFrom && diffDays(today, after.testFrom) <= 14 && profile.dismissed.test !== after.testFrom;
  const lastShot = now?.use.method === 'injection';
  const ask = !currentUse(profile) && !profile.dismissed.askMethod &&
    (profile.hormonal || (!!profile.contra?.uses.length && profile.pastPregnancies.length > 0));
  const periodEnded = periods.some((p) => p.end && diffDays(today, p.end) >= 0 && diffDays(today, p.end) <= 3);
  // Who has no forecast to be late for is asked before the warning for a pregnancy outside the womb.
  const couldAsk = !!now && now.period === 'none' && ['implant', 'ius'].includes(now.use.method) &&
    data.logs.some((l) => l.profileId === profile.id && diffDays(today, l.date) >= 0 && diffDays(today, l.date) < 7 &&
      ((l.pain ?? 0) >= 2 || l.symptoms.includes('pelvicPain') || l.flow === 'spotting')) &&
    !profile.dismissed.couldPregnant;

  return (
    <>
      {show && (line || now.chance === 'line') && (
        <Link href="/method/" className={cx(css.panel, css.methodCard)} data-testid="method-line">
          <span className={css.grow}>
            <strong>{t(`contra.m.${now.use.method}`)}</strong>
            {missed ? (
              <>
                <span className={css.sub}>{t(now.use.method === 'chhaya' ? 'contra.chhayaMissed' : 'contra.missed')}</span>
                {now.use.method !== 'chhaya' && <span className={css.sub}>{t('pack.missed')}</span>}
              </>
            ) : line && <span className={css.sub}>{t(line.key, { n: line.n ?? 0 })}</span>}
            {lastShot && now.state !== 'lapsed' && contraDates(now.use, today).map((d) => (
              <span key={d.date} className={css.sub}>{t('contra.shotDue', { date: formatDate(d.date, lang) })}</span>
            ))}
            <span className={css.sub}>{t('contra.never100')}</span>
          </span>
          <ChevronRight size={18} strokeWidth={1.75} aria-hidden />
        </Link>
      )}
      {rows}
      {show && now.use.strings && periodEnded && !(now.use.afterBirth && diffDays(today, now.use.start) < 42) && (
        <p className={cx(css.panel, css.warnPanel)}>{t('contra.checkStrings')}</p>
      )}
      {row && (
        <div className={cx(css.panel, css.worryRow)} data-testid="worried">
          <Button onClick={() => setWorried(true)}>{t('ec.row')}</Button>
          <Button variant="plain" onClick={() => dismiss('ec', event)}>{t('ec.notNow')}</Button>
          {after?.spotting && <p>{t('ec.spotting')}</p>}
        </div>
      )}
      {test && (
        <div className={cx(css.panel, css.warnPanel, css.above)} data-testid="test-notice">
          <p>{t('ec.test', { date: formatDate(after.testFrom, lang) })}</p>
          <p className="small">{t('ec.testMore')}</p>
          <Button variant="plain" onClick={() => dismiss('test', after.testFrom)}>{t('action.dismiss')}</Button>
        </div>
      )}
      {couldAsk && (
        <div className={cx(css.panel, css.warnPanel, css.above)}>
          <p>{t('contra.couldPregnant')}</p>
          <div className={css.links}>
            <Button onClick={() => dismiss('couldPregnant', today)}>{t('action.yes')}</Button>
            <Button onClick={() => dismiss('couldPregnant', '-')}>{t('action.no')}</Button>
          </div>
        </div>
      )}
      {ask && gate === 'ok' && (
        <div className={cx(css.panel, css.worryRow)}>
          <Link href="/method/">{t('contra.which')}</Link>
          <Button variant="plain" onClick={() => dismiss('askMethod', '1')}>{t('action.dismiss')}</Button>
        </div>
      )}
      {worried && <Worried after={after} onClose={() => setWorried(false)} />}
    </>
  );
}

export const MethodToday = () => <Strings need={['contra', 'mode']}><Cards /></Strings>;
