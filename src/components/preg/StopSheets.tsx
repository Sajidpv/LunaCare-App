'use client';

/* What follows "Stop pregnancy mode", and the page for when a pregnancy has ended. */
import { useState } from 'react';
import { useI18n, Strings } from '@/i18n';
import { formatRange } from '@/lib/dates';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Actions, Button, Sheet, Switch } from '../ui';
import { CallButtons } from './common';

function Loss({ onClose }: { onClose: () => void }) {
  const { t } = useI18n();
  return (
    <Sheet title={t('set.lossLink')} onClose={onClose}>
      {([1, 2, 3] as const).map((n) => <p key={n}>{t(`pg.loss${n}`)}</p>)}
      <p><strong>{t('pg.loss4')}</strong></p>
      <CallButtons />
      <p>{t('pg.loss5')}</p>
      <p>{t('pg.loss6')}</p>
    </Sheet>
  );
}

export const LossSheet = (props: { onClose: () => void }) => (
  <Strings need={['preg', 'extra']}><Loss {...props} /></Strings>
);

function Stopped({ onClose }: { onClose: () => void }) {
  const { data, profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const [ticked, setTicked] = useState<string[]>([]);
  const [loss, setLoss] = useState(false);
  const upcoming = data.plans
    .filter((p) => p.profileId === profile.id && p.kind === 'appointment' && p.end >= today)
    .sort((a, b) => a.start.localeCompare(b.start));
  const remove = () => {
    run(ticked.map((id) => ({ remove: { kind: 'plans' as const, id } })), t('care.deleted'));
    onClose();
  };
  if (loss) return <LossSheet onClose={onClose} />;
  return (
    <Sheet title={t('pg.removeTitle')} onClose={onClose}>
      {!upcoming.length && <p>{t('pg.noUpcoming')}</p>}
      <div>
        {upcoming.map((p) => (
          <Switch key={p.id} label={`${p.title}, ${formatRange(p.start, p.end, lang)}`} checked={ticked.includes(p.id)}
            onChange={(on) => setTicked(on ? [...ticked, p.id] : ticked.filter((x) => x !== p.id))} />
        ))}
      </div>
      <p className={css.muted}>{t('pg.removePhone')}</p>
      <Actions>
        <Button onClick={onClose}>{t('action.close')}</Button>
        {!!upcoming.length && <Button variant="primary" disabled={!ticked.length} onClick={remove}>{t('pg.remove')}</Button>}
      </Actions>
      <Button variant="plain" onClick={() => setLoss(true)}>{t('set.lossLink')}</Button>
    </Sheet>
  );
}

export const StopSheet = (props: { onClose: () => void }) => (
  <Strings need={['preg', 'care', 'extra']}><Stopped {...props} /></Strings>
);
