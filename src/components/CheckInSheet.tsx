'use client';

/* One sheet with flow, pain, mood, energy and today's list. */
import { useState } from 'react';
import { useI18n } from '@/i18n';
import { checkIn } from '@/lib/checkin';
import { FLOWS } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from './AppShell';
import css from './app.module.css';
import { TodayList } from './Daily';
import { energyOptions, moodOptions, painOptions } from './Faces';
import { LogSheet } from './lazy';
import { Actions, Button, Choice, cx, Multi, Sheet } from './ui';
import { useDayLog } from './useDayLog';

export function CheckInSheet(props: { auto: boolean; first: boolean; onMore: () => void; onClose: () => void }) {
  const { data, profile, today } = useApp();
  const { t } = useI18n();
  const log = data.logs.find((l) => l.profileId === profile.id && l.date === today);
  const { write, dialogs } = useDayLog(today);
  // Said here because the toast is behind the sheet.
  const [before] = useState(() => ({ logs: data.logs, ticks: data.ticks }));
  const saved = data.logs !== before.logs || data.ticks !== before.ticks;
  const { left, total } = checkIn(data, profile, today);

  return (
    <Sheet title={t('checkin.title')} onClose={props.onClose}>
      <p className={css.muted} role="status">
        {left ? t('checkin.left', { left, total }) : t('checkin.done')}
        {saved ? ` ${t('checkin.saved')}` : ''}
      </p>
      {profile.stage === 'pregnant' && <p className={cx(css.panel, css.alert)}>{t('preg.warning')}</p>}
      <Choice label={t('log.flow')} clearable value={log?.flow} onChange={(flow) => write({ flow })}
        options={FLOWS.map((f) => [f, t(`flow.${f}`)] as const)} />
      <Choice label={t('log.pain')} clearable value={log?.pain} onChange={(pain) => write({ pain })} options={painOptions(t)} />
      <Multi label={t('log.mood')} value={log?.moods ?? []} onChange={(moods) => write({ moods })} options={moodOptions(t)} />
      <Choice label={t('log.energy')} clearable value={log?.energy} onChange={(energy) => write({ energy })} options={energyOptions(t)} />
      <Button onClick={props.onMore}>{t('today.more')}</Button>
      {!profile.daily?.hidden && <TodayList />}
      <Actions>
        <Button variant={props.auto ? 'outline' : 'primary'} onClick={props.onClose}>
          {t(props.auto ? 'checkin.notNow' : 'action.done')}
        </Button>
        {props.auto && props.first && (
          <Button variant="plain" onClick={() => { void getStore().setPrefs({ checkInAuto: false }); props.onClose(); }}>
            {t('checkin.never')}
          </Button>
        )}
      </Actions>
      {dialogs}
    </Sheet>
  );
}

/** The same sheet, opened from the bar at the bottom. */
export function QuickSheet({ onClose }: { onClose: () => void }) {
  const { today } = useApp();
  const [more, setMore] = useState(false);
  return more
    ? <LogSheet date={today} onClose={onClose} />
    : <CheckInSheet auto={false} first={false} onClose={onClose} onMore={() => setMore(true)} />;
}
