'use client';

/* Today while cycling: the ring, the estimate, the period buttons and the history. */
import { ChevronRight } from 'lucide-react';
import Link from 'next/link';
import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { estimate, forecast } from '@/lib/cycle/estimate';
import type { Status } from '@/lib/cycle/status';
import { addDays, diffDays, formatDate, toDay } from '@/lib/dates';
import { engine } from '@/lib/cycle/hook';
import { newId } from '@/lib/id';
import { nextWords } from '@/lib/nextText';
import type { Period } from '@/lib/types';
import { useApp } from './AppShell';
import css from './app.module.css';
import { Blossom } from './Blossom';
import { TodayChance } from './Chance';
import { Health, MethodToday, Outlook, PeriodSheet, Ring } from './lazy';
import { Safety } from './Safety';
import { Actions, Button, cx, DateField, Sheet } from './ui';
import { usePeriodSave } from './usePeriods';
import { Weave } from './Weave';

function Statement({ state }: { state: Status }) {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const periods = data.periods.filter((p) => p.profileId === profile.id);
  const est = estimate(periods, profile);
  const next = forecast(est, today)?.windows[0];
  const words = next ? nextWords(next, lang) : undefined;
  const could = words ? [t('next.could', words), t('next.lasts', { n: est.p })] : [];
  const confidence =
    est.confidence === 'steady' ? t('confidence.steady', { n: est.n })
    : est.confidence === 'irregular' ? t('confidence.irregular')
    : est.n === 0 ? t('confidence.roughNone')
    : est.n === 1 ? t('confidence.roughOne')
    : t('confidence.rough', { n: est.n });

  let title = t('status.none');
  let lines: string[] = [];
  switch (state.kind) {
    case 'upcoming': {
      title = t('next.around', words!);
      const days = diffDays(state.window.center, today);
      lines = [...could, days > 1 ? t('status.inDays', { days }) : t('status.tomorrow'), confidence];
      break;
    }
    case 'due':
      title = t('status.due');
      lines = [`${t('next.around', words!)}.`, ...could, confidence];
      break;
    case 'bleeding':
      title = t(engine.m?.isMethodBleed(profile, state.period.start) ? 'contra.bleedDay' : 'status.bleeding', { day: state.day, n: state.day });
      lines = words ? [`${t('next.around', words)}.`, ...could, confidence] : [];
      break;
    case 'break':
      title = t('contra.break');
      break;
    case 'noDates':
      title = t('contra.noDates');
      break;
    case 'confirmEnd':
      title = t('status.confirmEnd');
      lines = words ? [`${t('next.around', words)}.`, ...could, confidence] : [];
      break;
    case 'lapsed':
      title = t('status.lapsed', { days: state.days });
      break;
    case 'late':
      title = state.days === 1 ? t('status.lateOne') : t('status.late', { days: state.days });
      lines = [
        t(profile.stage === 'firstPeriods' ? 'status.lateFirst' : 'status.lateCycling'),
        ...(state.rough ? [t('status.stillRough')] : []),
      ];
      break;
  }
  return (
    <div aria-live="polite" className={css.heroText}>
      <div className={css.statementRow}>
        <h1 className={cx('statement', css.statement)}>{title}</h1>
        <Blossom size={44} />
      </div>
      {!!lines.length && <p className={css.lead}>{lines.join(' ')}</p>}
      {(state.kind === 'late' || (!!next && ['upcoming', 'due', 'bleeding', 'confirmEnd'].includes(state.kind))) && <Safety />}
    </div>
  );
}

function PeriodButtons({ state }: { state: Status }) {
  const { profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const { save, dialogs } = usePeriodSave();
  const [picking, setPicking] = useState(false);
  const [editing, setEditing] = useState<Period | null>(null);
  const [ending, setEnding] = useState<Period | null>(null);
  const [endDate, setEndDate] = useState(today);

  const started = () =>
    save({ id: newId(), profileId: profile.id, start: today }, t('today.started', { date: formatDate(today, lang) }));
  const end = (period: Period, date: string) => {
    const next: Period = { ...period, end: date };
    delete next.bleedThrough;
    run([{ put: { kind: 'periods', value: next } }], t('today.ended', { date: formatDate(date, lang) }));
  };
  // Also reopens a period that was marked as ended.
  const still = (period: Period) => {
    const value: Period = { ...period, bleedThrough: today };
    delete value.end;
    run([{ put: { kind: 'periods', value } }], t('today.noted'));
  };

  const open = state.kind === 'bleeding' || state.kind === 'confirmEnd' ? state.period : null;
  const lastDay = ending && [today, addDays(ending.start, 29)].sort()[0];

  return (
    <div className={css.stack}>
      {state.kind === 'bleeding' && state.period.end ? (
        state.period.end === today ? (
          <>
            <p data-testid="ended-today">{t('today.endsToday')}</p>
            <Button wide onClick={() => still(state.period)}>{t('today.stillBleeding')}</Button>
          </>
        ) : (
          <Button variant="primary" wide onClick={() => end(state.period, today)}>{t('today.endedToday')}</Button>
        )
      ) : state.kind === 'bleeding' ? (
        <>
          <Button variant="primary" wide onClick={() => end(state.period, today)}>{t('today.endedToday')}</Button>
          <Button wide onClick={() => still(open!)}>{t('today.stillBleeding')}</Button>
        </>
      ) : state.kind === 'confirmEnd' ? (
        <>
          <Button variant="primary" wide onClick={() => { setEnding(state.period); setEndDate(''); }}>{t('today.endedOn')}</Button>
          <Button wide onClick={() => still(open!)}>{t('today.stillBleeding')}</Button>
        </>
      ) : (
        <Button variant="primary" wide onClick={started}>{t('today.startedToday')}</Button>
      )}
      {open ? (
        <Button variant="plain" onClick={() => setEditing(open)}>{t('today.changeDates')}</Button>
      ) : (
        <Button variant="plain" onClick={() => setPicking(true)}>{t('today.otherDay')}</Button>
      )}
      {editing && <PeriodSheet period={editing} onClose={() => setEditing(null)} />}
      {picking && <PeriodSheet onClose={() => setPicking(false)} />}
      {ending && (
        <Sheet title={t('today.endedOn')} onClose={() => setEnding(null)}>
          <DateField label={t('period.end')} value={endDate} min={ending.start} max={lastDay!} onChange={setEndDate} />
          <Actions>
            <Button onClick={() => setEnding(null)}>{t('action.cancel')}</Button>
            <Button
              variant="primary"
              disabled={!endDate || toDay(endDate) < toDay(ending.start) || endDate > lastDay!}
              onClick={() => { end(ending, endDate); setEnding(null); }}
            >
              {t('action.save')}
            </Button>
          </Actions>
        </Sheet>
      )}
      {dialogs}
    </div>
  );
}

function HistoryHeading() {
  const { t } = useI18n();
  return <h2 className={cx('heading', css.section)}>{t('today.history')}</h2>;
}

export function CycleHome({ state }: { state: Status }) {
  const { t } = useI18n();
  const { profile } = useApp();
  // Downloaded only when there is a method or a private note to speak about.
  const method = !!profile.contra || profile.hormonal || profile.showIntimacy;
  return (
    <>
      <div className={cx(css.panel, css.hero)}>
        {/* The whole of this block opens the calendar, through the link's stretched area. */}
        <div className={css.heroInfo} data-testid="hero-info">
          <Strings need={['ux', 'chart']}><Ring state={state} /></Strings>
          <Statement state={state} />
          {method && <MethodToday />}
          {state.kind !== 'none' && <TodayChance />}
          <Link href="/calendar/" className={css.heroLink}>
            {t('chance.open')}<ChevronRight size={18} strokeWidth={1.75} aria-hidden />
          </Link>
        </div>
        <PeriodButtons state={state} />
      </div>
      <Strings need={['ux', 'chart']}>
        <Health />
        <Outlook />
        <HistoryHeading />
      </Strings>
      <Weave cycles={3} />
    </>
  );
}
