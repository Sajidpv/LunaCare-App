'use client';

/* The only suggestion of a cup: quiet, after a period, and easy to put away for good. */
import Link from 'next/link';
import { Strings, useI18n } from '@/i18n';
import { cupCard, cupLater } from '@/lib/products';
import type { Profile } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Button, buttonClass, cx } from '../ui';

function Card() {
  const { data, prefs, profile, today } = useApp();
  const { t } = useI18n();
  if (prefs.discreet || !cupCard(data, profile, today)) return null;
  const save = (value: Profile) => void getStore().commit([{ put: { kind: 'profiles', value } }]);
  const later = () => save(cupLater(profile, today));
  return (
    <div className={css.panel} data-testid="cup-card">
      <h2 className="heading">{t('cup.card.title')}</h2>
      <p>{t('cup.card.body')}</p>
      <div className={cx(css.links)}>
        <Link href="/cup/" className={buttonClass('primary')} onClick={later}>{t('cup.card.open')}</Link>
        <Button variant="plain" onClick={later}>{t('cup.card.later')}</Button>
        <Button variant="plain" onClick={() => save({ ...profile, dismissed: { ...profile.dismissed, cupCard: 'never' } })}>
          {t('cup.card.never')}
        </Button>
      </div>
    </div>
  );
}

export const CupCard = () => <Strings need={['prod']}><Card /></Strings>;
