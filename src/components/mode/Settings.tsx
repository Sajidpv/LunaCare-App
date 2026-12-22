'use client';

/* Perimenopause and body notes. Off until she turns them on; nothing suggests them. */
import { Strings, useI18n } from '@/i18n';
import { bodyGate, periGate } from '@/lib/gates';
import type { Profile } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Choice, Switch } from '../ui';

function View() {
  const { profile, today } = useApp();
  const { t } = useI18n();
  const save = (patch: Partial<Profile>) => void getStore().commit([{ put: { kind: 'profiles', value: { ...profile, ...patch } } }]);
  const peri = periGate(profile, today);
  const body = bodyGate(profile, today);
  const notes = profile.bodyNotes ?? { mucus: false, basal: false };
  return (
    <>
      {peri !== 'hidden' && (
        <section className={css.panel} data-testid="peri-settings">
          <h2 className="heading">{t('peri.title')}</h2>
          <p>{t('peri.opening')}</p>
          <p className={css.muted}>{t('peri.age')}</p>
          {peri === 'ask' ? (
            <Choice label={t('prod.adult')} value={undefined}
              onChange={(v) => v && save({ products: { ...(profile.products ?? { using: [] }), adult: v === 'yes' } })}
              options={[['yes', t('action.yes')], ['no', t('action.no')]]} />
          ) : (
            <Switch label={t('peri.title')} checked={!!profile.peri?.on}
              onChange={(on) => save({ peri: { since: today, ...profile.peri, on } })} />
          )}
        </section>
      )}
      {body && (
        <section className={css.panel}>
          <p><strong>{t('body.caution')}</strong></p>
          <Switch label={t('body.mucusSwitch')} checked={notes.mucus} onChange={(mucus) => save({ bodyNotes: { ...notes, mucus } })} />
          <Switch label={t('body.basalSwitch')} checked={notes.basal} onChange={(basal) => save({ bodyNotes: { ...notes, basal } })} />
        </section>
      )}
    </>
  );
}

export const ModeSettings = () => <Strings need={['mode', 'prod']}><View /></Strings>;
