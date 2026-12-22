'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import { Blossom } from '@/components/Blossom';
import css from '@/components/app.module.css';
import type { Point } from '@/components/LineChart';
import { Basal, Changes, Health, Insights, LineChart, OptInSheet, Outlook, PeriodSheet, ProductChart } from '@/components/lazy';
import { Safety } from '@/components/Safety';
import { Button, buttonClass, cx } from '@/components/ui';
import { Weave } from '@/components/Weave';
import { useSymptomName } from '@/components/useSymptomName';
import { useI18n, Strings } from '@/i18n';
import { bodyGate } from '@/lib/gates';
import { needsSym } from '@/lib/symptomIds';
import { isTeen } from '@/lib/bodysigns';
import { periodsSinceRestart } from '@/lib/cycle/common';
import { estimate, usableLengths } from '@/lib/cycle/estimate';
import { symptomPatterns } from '@/lib/cycle/patterns';
import { addDays, formatDate } from '@/lib/dates';
import type { Period } from '@/lib/types';

function Cycles() {
  const { data, profile, prefs, today } = useApp();
  const { t, lang } = useI18n();
  const router = useRouter();
  const [editing, setEditing] = useState<Period | null>(null);
  const [optIn, setOptIn] = useState(false);
  const [allPatterns, setAllPatterns] = useState(false);
  const name = useSymptomName();

  const periods = data.periods.filter((p) => p.profileId === profile.id);
  const logs = data.logs
    .filter((l) => l.profileId === profile.id && l.date <= today)
    .sort((a, b) => a.date.localeCompare(b.date));
  const est = estimate(periods, profile);
  const lengths = usableLengths(periods, profile).slice(-12);
  const patterns = symptomPatterns(profile, periods, logs);
  const has = periodsSinceRestart(periods, profile).length > 0;

  const since = addDays(today, -90);
  const series = (read: (l: (typeof logs)[number]) => number | undefined): Point[] =>
    logs.filter((l) => l.date >= since).flatMap((l) => {
      const value = read(l);
      return value === undefined ? [] : [{ date: l.date, value }];
    });
  const temps = series((l) =>
    l.tempC === undefined || prefs.tempUnit === 'C' ? l.tempC
      : Math.round((l.tempC * 9 / 5 + 32) * (l.basal ? 100 : 10)) / (l.basal ? 100 : 10));
  const weights = isTeen(profile, today) || profile.stage === 'pregnant' ? [] : series((l) => l.weightKg);

  const year = today.slice(0, 4);
  const leave = new Map<string, number>();
  for (const l of logs) {
    if (l.leave && l.date.startsWith(year)) {
      const month = l.date.slice(0, 7);
      leave.set(month, (leave.get(month) ?? 0) + (l.leave === 'half' ? 0.5 : 1));
    }
  }
  const leaveTotal = [...leave.values()].reduce((a, b) => a + b, 0);
  const on = profile.bodySigns?.enabled;

  return (
    <div className={css.columns}>
      <div>
        <Strings need={['ux']}><Health /></Strings>
        {has ? (
          <>
            <h1 className={cx('statement', css.statement)}>{t('cycles.usually', { n: est.m })}</h1>
            <p className={css.lead}>
              {lengths.length > 0 && <>{t('cycles.range', { min: Math.min(...lengths), max: Math.max(...lengths) })}<br /></>}
              {t('cycles.periodLength', { n: est.p })}
              <br />
              {est.confidence === 'steady' ? t('confidence.steady', { n: est.n })
                : est.confidence === 'irregular' ? t('confidence.irregular')
                : est.n === 0 ? t('confidence.roughNone')
                : est.n === 1 ? t('confidence.roughOne')
                : t('confidence.rough', { n: est.n })}
            </p>
            <Safety />
            <h2 className={css.sr}>{t('cycles.title')}</h2>
            <Weave cycles={11} onSelect={setEditing} />
          </>
        ) : (
          <>
            <h1 className={cx('title', css.statement)}>{t('cycles.title')}</h1>
            <div className={css.empty}><Blossom size={40} /><p>{t('cycles.empty')}</p></div>
          </>
        )}
        <Strings need={['ux', 'chart']}>
          <Outlook />
          <Insights />
        </Strings>
        {data.ticks.some((x) => x.profileId === profile.id && x.product) && <ProductChart />}
      </div>

      <div>
        <section className={css.section}>
          <h2 className="heading">{t('cycles.patterns')}</h2>
          {!patterns.length && <p className={css.muted}>{t('cycles.patternsEmpty')}</p>}
          <ul className={css.list}>
            {patterns.slice(0, allPatterns ? undefined : 8).map((p) => (
              <li key={p.symptom} className={css.row}>
                <span className={css.grow}>
                  {name(p.symptom)}
                  <span className={css.sub}>
                    {p.fromDay === p.toDay
                      ? t('cycles.patternDay', { from: p.fromDay, count: p.inCycles, total: p.ofCycles })
                      : t('cycles.patternDays', { from: p.fromDay, to: p.toDay, count: p.inCycles, total: p.ofCycles })}
                  </span>
                </span>
              </li>
            ))}
          </ul>
          {patterns.length > 8 && <Button variant="plain" onClick={() => setAllPatterns(!allPatterns)}>{t(allPatterns ? 'action.showLess' : 'action.showAll')}</Button>}
        </section>
        {profile.peri?.on && profile.stage === 'cycling' && <Changes />}
        {(profile.bodyNotes?.mucus || profile.bodyNotes?.basal) && bodyGate(profile, today) && <Basal />}
        {temps.length > 0 && <LineChart name={t('cycles.temp')} points={temps} gap={1} />}
        {weights.length > 0 && <LineChart name={t('cycles.weight')} points={weights} gap={7} />}
        {leaveTotal > 0 && (
          <section className={css.section}>
            <h2 className="heading">{t('cycles.leave')}</h2>
            <p>{t('cycles.leaveYear', { n: leaveTotal })}</p>
            {[...leave].map(([month, n]) => (
              <p key={month} className={css.muted}>
                {t('cycles.leaveMonth', { month: formatDate(`${month}-01`, lang, { month: 'long' }), n })}
              </p>
            ))}
          </section>
        )}
        <div className={css.section}>
          <Link href="/doctor/" className={buttonClass('outline', true)}>{t('doc.make')}</Link>
        </div>
        <div className={css.section}>
          {on ? (
            <Link href="/signs/" className={buttonClass('plain')}>{t('signs.open')}</Link>
          ) : (
            <Button variant="plain" onClick={() => setOptIn(true)}>{t('signs.entry')}</Button>
          )}
        </div>
      </div>
      {editing && <PeriodSheet period={editing} onClose={() => setEditing(null)} />}
      {optIn && <OptInSheet onClose={() => setOptIn(false)} onDone={() => router.push('/signs/')} />}
    </div>
  );
}

/* The later symptom names are downloaded only when one of them was logged. */
function SymStrings({ children }: { children: React.ReactNode }) {
  const { data } = useApp();
  return needsSym(data.logs) ? <Strings need={['sym']}>{children}</Strings> : children;
}

export default function Page() {
  return (
    <Strings need={['pages']}>
      <SymStrings><Cycles /></SymStrings>
    </Strings>
  );
}
