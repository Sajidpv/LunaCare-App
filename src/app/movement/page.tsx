'use client';

import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { Guide } from '@/components/Guide';
import { Moves } from '@/components/Moves';
import { Button, Choice, cx } from '@/components/ui';
import { Strings, useI18n } from '@/i18n';
import { activeItems } from '@/lib/daily';
import { addDays, formatDate, timeLocal, weekday } from '@/lib/dates';
import { newId } from '@/lib/id';
import { LEVELS, PLANS, type PlanDay } from '@/lib/movement';
import type { Op } from '@/lib/store';
import type { RoutineItem } from '@/lib/types';
import { getStore } from '@/lib/useStore';

/** Above every plan and never collapsed. */
function Stops() {
  const { t } = useI18n();
  return (
    <section className={cx(css.section, css.panel, css.stops)} data-testid="safety-stops">
      <h2 className="heading">{t('move.stopTitle')}</h2>
      <p><strong>{t('move.stopNow')}</strong></p>
      <p>{t('move.stopDoctor')}</p>
      <p>{t('move.warmUp')}</p>
      <p>{t('move.afterIllness')}</p>
    </section>
  );
}

function Adult() {
  const { data, profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const signs = profile.bodySigns!;
  const level = signs.level;
  const todayIndex = (weekday(today) + 6) % 7;

  const done = (day: PlanDay) => {
    let item: RoutineItem | undefined = activeItems(data, profile.id).find((i) => i.kind === 'exercise');
    const ops: Op[] = [];
    if (!item) {
      const old = data.routines.find((r) => r.profileId === profile.id && r.kind === 'exercise');
      item = old
        ? { ...old, archived: false }
        : { id: newId(), profileId: profile.id, kind: 'exercise', repeat: true, show: 'daily', order: activeItems(data, profile.id).length + 1 };
      ops.push({ put: { kind: 'routines', value: item } });
    }
    ops.push({
      put: {
        kind: 'ticks',
        value: { id: newId(), profileId: profile.id, itemId: item.id, date: today, time: timeLocal(), minutes: day.minutes, note: t(`move.${day.id}`) },
      },
    });
    run(ops, t('today.noted'));
  };

  return (
    <>
      <p>{t('move.guideline')}</p>
      <p>{t('move.moderate')}</p>
      <p>{t('signs.noBest')}</p>
      <Stops />
      <div className={css.section}>
        <Choice label={t('move.level')} value={level}
          onChange={(v) => v && void getStore().commit([{ put: { kind: 'profiles', value: { ...profile, bodySigns: { ...signs, level: v } } } }])}
          options={LEVELS.map((l) => [l, t(`move.${l}`)] as const)} />
      </div>
      {level === 'beginner' && <p>{t('move.beginnerHint')}</p>}
      <ul className={css.list}>
        {PLANS[level].map((day, i) => {
          const label = t(`move.${day.id}`);
          const ticked = i === todayIndex && data.ticks.some((x) => x.profileId === profile.id && x.date === today && x.note === label);
          return (
            <li key={i} className={css.row}>
              <span className={css.grow}>
                {label}
                {/* 2024-01-01 was a Monday. */}
                <span className={css.sub}>{formatDate(addDays('2024-01-01', i), lang, { weekday: 'long' })}</span>
              </span>
              {i === todayIndex && day.minutes > 0 && (
                ticked ? <span>{t('move.done')}</span> : (
                  <Button aria-label={t('move.markDone', { name: label })} onClick={() => done(day)}>{t('action.done')}</Button>
                )
              )}
            </li>
          );
        })}
      </ul>
      <section className={css.section}>
        <h2 className="heading">{t('move.strengthTitle')}</h2>
        <Moves />
      </section>
      <section className={css.section}>
        <p>{t('move.rain')}</p>
        <p>{t('move.periods')}</p>
      </section>
    </>
  );
}

function Teen() {
  const { t } = useI18n();
  return (
    <>
      <Stops />
      <p className={css.section}>{t('move.teen')}</p>
      <p>{t('move.teenIdeas')}</p>
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['pages', 'extra']}>
      <Guide title="move.title">{(mode) => (mode === 'adult' ? <Adult /> : <Teen />)}</Guide>
    </Strings>
  );
}
