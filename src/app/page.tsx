'use client';

import Link from 'next/link';
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { CheckIn, CycleHome, FirstPeriod, Health, LogSheet, PeriToday, PregnancyHome, StopSheet } from '@/components/lazy';
import { PresetOffer, TodayList } from '@/components/Daily';
import { moodOptions, painOptions } from '@/components/Faces';
import { useDayLog } from '@/components/useDayLog';
import { Notices } from '@/components/Notices';
import { Actions, Button, buttonClass, Chip, Choice, cx, Multi } from '@/components/ui';
import { Strings, useI18n } from '@/i18n';
import { awaitingFirst } from '@/lib/family';
import { stopPregnancy } from '@/lib/cycle/pregnancy';
import { status } from '@/lib/cycle/status';
import { toDay } from '@/lib/dates';
import { FLOWS } from '@/lib/types';

function QuickLog() {
  const { data, profile, today } = useApp();
  const { t } = useI18n();
  const log = data.logs.find((l) => l.profileId === profile.id && l.date === today);
  const [open, setOpen] = useState<'flow' | 'pain' | 'mood' | null>(null);
  const [more, setMore] = useState(false);
  const { write, dialogs } = useDayLog(today);
  return (
    <section className={cx(css.section, css.panel)}>
      <h2 className="heading">{t('today.how')}</h2>
      <Actions>
        {(['flow', 'pain', 'mood'] as const).map((id) => (
          <Chip key={id} on={open === id} onClick={() => setOpen(open === id ? null : id)}>{t(`today.${id}`)}</Chip>
        ))}
        <Chip on={false} onClick={() => setMore(true)}>{t('today.more')}</Chip>
      </Actions>
      {open === 'flow' && (
        <Choice label={t('log.flow')} clearable value={log?.flow} onChange={(flow) => write({ flow })}
          options={FLOWS.map((f) => [f, t(`flow.${f}`)] as const)} />
      )}
      {open === 'pain' && (
        <Choice label={t('log.pain')} clearable value={log?.pain} onChange={(pain) => write({ pain })} options={painOptions(t)} />
      )}
      {open === 'mood' && (
        <Multi label={t('log.mood')} value={log?.moods ?? []} onChange={(moods) => write({ moods })} options={moodOptions(t)} />
      )}
      {more && <LogSheet date={today} onClose={() => setMore(false)} />}
      {dialogs}
    </section>
  );
}

const FACTS = ['gaps', 'range', 'bag', 'change', 'adult', 'doctor'] as const;

function FirstPeriods() {
  const { today } = useApp();
  const { t } = useI18n();
  const [index, setIndex] = useState(() => toDay(today) % FACTS.length);
  return (
    <section className={cx(css.section, css.panel)}>
      <h2 className="heading">{t('first.title')}</h2>
      <p aria-live="polite">{t(`first.${FACTS[index]}`)}</p>
      <Strings need={['ux']}><LearnLink /></Strings>
      <Button variant="plain" onClick={() => setIndex((index + 1) % FACTS.length)}>{t('first.more')}</Button>
    </section>
  );
}

/* Reads its words here, so it is drawn again once they have arrived. */
function LearnLink() {
  const { t } = useI18n();
  return <Link href="/learn/" className={buttonClass()}>{t('learn.title')}</Link>;
}

export default function Today() {
  const { data, profile, today, run } = useApp();
  const { t } = useI18n();
  // Held here: stopping removes the pregnancy screen that asked for it.
  const [stopped, setStopped] = useState(false);
  const stop = () => {
    run([{ put: { kind: 'profiles', value: stopPregnancy(profile, today) } }], t('today.noted'));
    setStopped(true);
  };
  const state = status(data.periods.filter((p) => p.profileId === profile.id), profile, today, data.items.filter((i) => i.profileId === profile.id));
  const list = !profile.daily?.hidden && <TodayList />;

  const top = (
    <Strings need={['ux']}>
      <CheckIn />
    </Strings>
  );

  return (
    <div className={css.columns}>
      <div>
        {profile.stage === 'pregnant' ? (
          <Strings need={['preg', 'weeks']}><PregnancyHome onStop={stop} top={top} /></Strings>
        ) : awaitingFirst(data, profile) ? (
          <>
            {top}
            <Strings need={['extra']}><FirstPeriod /></Strings>
          </>
        ) : (
          <>
            {top}
            {profile.contra
              ? <Strings need={['contra']}><CycleHome state={state} /></Strings>
              : <CycleHome state={state} />}
          </>
        )}
      </div>
      <div>
        {(profile.stage === 'pregnant' || awaitingFirst(data, profile)) && <Strings need={['ux']}><Health /></Strings>}
        {stopped && <StopSheet onClose={() => setStopped(false)} />}
        {profile.peri?.on && profile.stage === 'cycling' && <PeriToday />}
        <QuickLog />
        <Notices />
        {list}
        <PresetOffer />
        {profile.stage === 'firstPeriods' && <FirstPeriods />}
      </div>
    </div>
  );
}
