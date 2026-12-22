'use client';

/* The one question about a long gap, the 12-month card and the symptoms asked first. */
import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { bleedingDays, longGap, yearWithout } from '@/lib/cycle/gap';
import { emptyLog } from '@/lib/daily';
import { formatDate } from '@/lib/dates';
import { newId } from '@/lib/id';
import { PERI_FIRST } from '@/lib/symptoms';
import type { Profile } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { PeriodSheet } from '../lazy';
import { Button, cx, Multi } from '../ui';
import { useDayLog } from '../useDayLog';

function View() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const { write, dialogs } = useDayLog(today);
  const [adding, setAdding] = useState(false);
  const save = (patch: Partial<Profile>) => void getStore().commit([{ put: { kind: 'profiles', value: { ...profile, ...patch } } }]);
  const dismiss = (id: string, value: string) => save({ dismissed: { ...profile.dismissed, [id]: value } });
  const date = (d: string) => formatDate(d, lang, { day: 'numeric', month: 'short', year: 'numeric' });
  const gap = longGap(profile, data.periods, data.logs, today);
  const ask = gap && profile.peri!.confirmedGap !== gap.to && profile.dismissed['peri:gap'] !== gap.to;
  const last = bleedingDays(profile, data.periods, data.logs).filter((d) => d <= today).at(-1);
  const year = !profile.hormonal && yearWithout(profile, data.periods, data.logs, today) && profile.dismissed['peri:year'] !== last;
  const log = data.logs.find((l) => l.profileId === profile.id && l.date === today) ?? emptyLog(newId(), profile.id, today);
  return (
    <div className={cx(css.section, css.stack)}>
      {ask && (
        <div className={cx(css.panel, css.warnPanel)} data-testid="gap-ask">
          <p>{t('peri.askGap', { from: date(gap.from), to: date(gap.to) })}</p>
          <div className={css.links}>
            <Button onClick={() => save({ peri: { ...profile.peri!, confirmedGap: gap.to } })}>{t('peri.gapYes')}</Button>
            <Button variant="plain" onClick={() => { dismiss('peri:gap', gap.to); setAdding(true); }}>{t('peri.gapNo')}</Button>
          </div>
        </div>
      )}
      {gap && profile.peri!.confirmedGap === gap.to && (
        <p className={cx(css.panel, css.warnPanel)}>{t('peri.check')}</p>
      )}
      {year && (
        <div className={css.panel} data-testid="year-card">
          <p>{t('peri.year')}</p>
          <Button variant="plain" onClick={() => dismiss('peri:year', last!)}>{t('action.dismiss')}</Button>
        </div>
      )}
      <div className={css.panel}>
        <Multi label={t('log.symptoms')} value={log.symptoms} onChange={(symptoms) => write({ symptoms })}
          options={PERI_FIRST.map((s) => [s, t(`symptom.${s}`)] as const)} />
      </div>
      {adding && <PeriodSheet onClose={() => setAdding(false)} />}
      {dialogs}
    </div>
  );
}

export const PeriToday = () => <Strings need={['mode', 'sym']}><View /></Strings>;
