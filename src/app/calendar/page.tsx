'use client';

import { ChevronLeft, ChevronRight } from 'lucide-react';
import { useRef, useState, type KeyboardEvent } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { ChanceNotes, levelKey, NoLevel, useChance } from '@/components/Chance';
import { contraDates } from '@/lib/contra';
import { currentUse, isMethodBleed, methodState } from '@/lib/cycle/method';
import { Timeline } from '@/components/Timeline';
import { DayActions } from '@/components/DayActions';
import { PeriodSheet } from '@/components/lazy';
import { FamilyCheck } from '@/components/FamilyCheck';
import { Plans } from '@/components/Plans';
import { Safety } from '@/components/Safety';
import { ShareDates } from '@/components/Share';
import { Button, cx } from '@/components/ui';
import { useI18n, Strings } from '@/i18n';
import { DAY_LEVELS } from '@/lib/cycle/chance';
import { drawnEndDay, periodsSinceRestart } from '@/lib/cycle/common';
import { estimate, forecast } from '@/lib/cycle/estimate';
import { status } from '@/lib/cycle/status';
import { addDays, addMonths, formatDate, formatRange, fromDay, toDay, weekday } from '@/lib/dates';
import { nextWords } from '@/lib/nextText';
import type { ISODate, Period } from '@/lib/types';

const monthStart = (d: ISODate) => `${d.slice(0, 7)}-01`;

function Calendar() {
  const { data, profile, prefs, today } = useApp();
  const { t, lang } = useI18n();
  const [selected, setSelected] = useState(today);
  const [periodSheet, setPeriodSheet] = useState<{ period?: Period; start?: ISODate } | null>(null);
  const grid = useRef<HTMLDivElement>(null);
  const swipe = useRef<number | null>(null);

  const pregnant = profile.stage === 'pregnant';
  const periods = data.periods.filter((p) => p.profileId === profile.id);
  const est = estimate(periods, profile);
  const drawn = periodsSinceRestart(periods, profile).length
    ? periods.map((p) => ({ period: p, from: toDay(p.start), to: drawnEndDay(p, est.p, today) }))
    : [];
  const windows = pregnant ? [] : (forecast(est, today)?.windows ?? []);
  const daily = useChance();
  const periodOn = (date: ISODate) => drawn.find((d) => toDay(date) >= d.from && toDay(date) <= d.to);
  // Likely period days; the lighter possible-start range is drawn for the next period only.
  const isExpected = (date: ISODate) =>
    date >= today && !periodOn(date) && windows.some((w) => date >= w.center && date <= addDays(w.center, est.p - 1));
  const rangeOn = (date: ISODate) =>
    windows.find((w) => (date >= w.from && date <= w.to) || (date >= w.center && date <= addDays(w.center, est.p - 1)));
  const isPossible = (date: ISODate) =>
    date >= today && !periodOn(date) && !isExpected(date) && !!windows[0] && date >= windows[0].from && date <= windows[0].to;
  const levelOn = (date: ISODate) => (daily?.show ? daily.on(date) : undefined);
  const private_ = !prefs.discreet && !pregnant;
  const method = private_ ? methodState(profile, periods, today, data.items.filter((i) => i.profileId === profile.id)) : undefined;
  // Break days repeat every 28 from the one found.
  const breakOn = (date: ISODate) => {
    const b = method?.break;
    if (!b || date < today) return false;
    return (((toDay(date) - toDay(b.from)) % 28) + 28) % 28 <= toDay(b.to) - toDay(b.from);
  };
  const planned = private_ ? contraDates(currentUse(profile), today).filter((d) => d.what === 'shot' || d.what === 'replace') : [];
  const sexDays = new Set(private_ && profile.showIntimacy && profile.contra?.onCalendar
    ? data.logs.filter((l) => l.profileId === profile.id && (l.intimacy || l.sex || l.ec)).map((l) => l.date)
    : []);
  const noted = new Set([
    ...data.logs.filter((l) => l.profileId === profile.id).map((l) => l.date),
    ...data.ticks.filter((x) => x.profileId === profile.id).map((x) => x.date),
  ]);

  const describe = (date: ISODate) => {
    const found = periodOn(date);
    const level = levelOn(date);
    return [
      date === today ? t('calendar.today') : '',
      found ? t(isMethodBleed(profile, found.period.start) ? 'contra.bleedDay' : 'calendar.periodDay', { day: toDay(date) - found.from + 1, n: toDay(date) - found.from + 1 }) : '',
      breakOn(date) ? t('contra.break') : '',
      ...planned.filter((d) => d.date === date).map((d) => t(`contra.what.${d.what}`)),
      sexDays.has(date) ? t('sex.private') : '',
      isExpected(date) ? t('calendar.expectedDay') : '',
      isPossible(date) ? t('calendar.possibleDay') : '',
      level && !(found && level === 'period') ? t(levelKey(daily, level)) : '',
      noted.has(date) ? t('calendar.notes') : '',
    ].filter(Boolean);
  };

  const first = monthStart(selected);
  const lead = (weekday(first) - prefs.weekStart + 7) % 7;
  const start = toDay(first) - lead;
  const length = toDay(monthStart(addDays(first, 32))) - toDay(first);
  const weeks = Math.ceil((lead + length) / 7);

  const move = (date: ISODate, focus = false) => {
    setSelected(date);
    if (focus) {
      requestAnimationFrame(() => grid.current?.querySelector<HTMLButtonElement>(`[data-date="${date}"]`)?.focus());
    }
  };
  const onKey = (e: KeyboardEvent) => {
    const steps: Record<string, number> = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -7, ArrowDown: 7 };
    let next: ISODate;
    if (e.key in steps) next = addDays(selected, steps[e.key]);
    else if (e.key === 'PageUp') next = addMonths(selected, -1);
    else if (e.key === 'PageDown') next = addMonths(selected, 1);
    else return;
    e.preventDefault();
    move(next, true);
  };

  // An open period still going on covers every day up to today, even past its usual length.
  const state = status(periods, profile, today);
  const current = state.kind === 'bleeding' && selected >= state.period.start && selected <= today ? state.period : undefined;
  const editable = periodOn(selected)?.period ?? current;
  const month = formatDate(first, lang, { month: 'long', year: 'numeric' });

  return (
    <div className={css.columns}>
      <div>
        <div className={css.monthHead}>
          <Button variant="icon" aria-label={t('calendar.prev')} onClick={() => move(addMonths(selected, -1))}>
            <ChevronLeft size={22} strokeWidth={1.75} aria-hidden />
          </Button>
          <h1 className="title" aria-live="polite">{month}</h1>
          <Button variant="icon" aria-label={t('calendar.next')} onClick={() => move(addMonths(selected, 1))}>
            <ChevronRight size={22} strokeWidth={1.75} aria-hidden />
          </Button>
        </div>
        <div className={cx(css.panel, css.calendarCard)}>
        <div
          ref={grid}
          role="grid"
          aria-label={month}
          onKeyDown={onKey}
          onTouchStart={(e) => (swipe.current = e.touches[0].clientX)}
          onTouchEnd={(e) => {
            const dx = e.changedTouches[0].clientX - (swipe.current ?? e.changedTouches[0].clientX);
            if (Math.abs(dx) > 60) move(addMonths(selected, dx < 0 ? 1 : -1));
          }}
        >
          <div role="row" className={css.week}>
            {Array.from({ length: 7 }, (_, i) => fromDay(start + i)).map((d) => (
              <span role="columnheader" key={d} className={css.weekday} aria-label={formatDate(d, lang, { weekday: 'long' })}>
                {formatDate(d, lang, { weekday: lang === 'ml' ? 'narrow' : 'short' })}
              </span>
            ))}
          </div>
          {Array.from({ length: weeks }, (_, w) => (
            <div role="row" className={css.week} key={w}>
              {Array.from({ length: 7 }, (_, i) => {
                const date = fromDay(start + w * 7 + i);
                if (date.slice(0, 7) !== first.slice(0, 7)) return <span role="gridcell" key={date} />;
                const run = periodOn(date);
                const day = toDay(date);
                const level = levelOn(date);
                return (
                  <button
                    type="button"
                    role="gridcell"
                    key={date}
                    data-date={date}
                    tabIndex={date === selected ? 0 : -1}
                    aria-selected={date === selected}
                    aria-label={[formatDate(date, lang), ...describe(date)].join(', ')}
                    onClick={() => move(date)}
                    className={cx(
                      css.day, 'figure',
                      level && css[`day-${level}`],
                      isPossible(date) && css.possibleDay,
                      isExpected(date) && css.expectedDay,
                      breakOn(date) && css.breakDay,
                      run && css.logged,
                      run && day === run.from && css.runStart,
                      run && day === run.to && css.runEnd,
                      date === today && css.isToday,
                      date === selected && css.selected,
                    )}
                  >
                    {Number(date.slice(8))}
                    {level && !run && (
                      <span className={css.dayMark} data-mark={t(`chance.mark.${level}`)} aria-hidden />
                    )}
                    {sexDays.has(date) && <span className={css.sexMark} aria-hidden />}
                    {planned.some((d) => d.date === date) && <span className={css.planDot} aria-hidden />}
                    {noted.has(date) && <span className={cx(css.dot, level && !run && css.dotTop)} />}
                  </button>
                );
              })}
            </div>
          ))}
        </div>
        </div>
        <ul className={css.key} aria-label={t('calendar.key')}>
          {!pregnant && (
            <>
              <li><span className={cx(css.swatch, css.logged)} />{t('calendar.logged')}</li>
              <li><span className={cx(css.swatch, css.expectedDay)} />{t('calendar.expected')}</li>
              <li><span className={cx(css.swatch, css.possibleDay)} />{t('calendar.possible')}</li>
              {daily?.show && DAY_LEVELS.map((level) => (
                <li key={level}>
                  <span className={cx(css.levelMark, css[`level-${level}`])} aria-hidden>{t(`chance.mark.${level}`)}</span>
                  {t(levelKey(daily, level))}
                </li>
              ))}
            </>
          )}
          <li><span className={cx(css.swatch, css.isToday)} />{t('calendar.today')}</li>
          <li><span className={css.swatch}><span className={css.dot} /></span>{t('calendar.notes')}</li>
        </ul>
        {daily && (daily.show
          ? <ChanceNotes value={daily} />
          : <NoLevel reason={daily.reason} />)}
        {windows[0] && <Safety />}
        {windows[0] && (
          <div className={css.section}>
            <Strings need={['extra']}><ShareDates window={windows[0]} /></Strings>
          </div>
        )}
      </div>

      <div>
        <section className={css.section} data-testid="day-details">
          <h2 className="heading">{formatDate(selected, lang, { weekday: 'long', day: 'numeric', month: 'long' })}</h2>
          {describe(selected).filter((s) => s !== t('calendar.today') && s !== t('calendar.notes')).map((s) => (
            <p key={s}>{s}</p>
          ))}
          {selected >= today && !periodOn(selected) && rangeOn(selected) && (
            <p className={css.muted}>{t('clash.range', nextWords(rangeOn(selected)!, lang))}</p>
          )}
          {levelOn(selected) && <p className={cx('small', css.muted)}>{t('chance.caution')}</p>}
          {/* A new date starts fresh: no sheet or question carries over. */}
          <DayActions key={selected} date={selected} inPeriod={editable} />
          {selected <= today && <Timeline date={selected} />}
        </section>
        {!pregnant && (
          <section className={cx(css.section, css.panel)} data-testid="past-periods">
            <h2 className="heading">{t('calendar.past')}</h2>
            {!periods.length && <p className={css.muted}>{t('calendar.pastEmpty')}</p>}
            <ul className={css.list}>
              {[...periods].sort((a, b) => b.start.localeCompare(a.start)).slice(0, 12).map((p) => (
                <li key={p.id}>
                  <button type="button" className={css.rowButton} onClick={() => setPeriodSheet({ period: p })}>
                    <span className={css.grow}>
                      {p.end ? formatRange(p.start, p.end, lang) : formatDate(p.start, lang)}
                      <span className={css.sub}>
                        {p.end ? t('calendar.pastDays', { n: toDay(p.end) - toDay(p.start) + 1 }) : t('calendar.pastOpen')}
                      </span>
                    </span>
                    <span>{t('action.edit')}</span>
                  </button>
                </li>
              ))}
            </ul>
            <Button wide onClick={() => setPeriodSheet({})}>{t('calendar.pastAdd')}</Button>
          </section>
        )}
        <Plans />
        <Strings need={['extra']}><FamilyCheck /></Strings>
      </div>
      {periodSheet && <PeriodSheet {...periodSheet} onClose={() => setPeriodSheet(null)} />}
    </div>
  );
}

export default function Page() {
  const { profile } = useApp();
  return (
    <Strings need={profile.contra ? ['pages', 'sym', 'contra'] : ['pages', 'sym']}>
      <Calendar />
    </Strings>
  );
}
