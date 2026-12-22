'use client';

/* One large button per product, the last used first. */
import { Strings, useI18n } from '@/i18n';
import { lastUsedFirst } from '@/lib/products';
import type { RoutineTick } from '@/lib/types';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Button, Sheet } from '../ui';
import { useChange } from './useChange';

interface Props { onClose: () => void; onEdit: (tick: RoutineTick) => void }

function Buttons({ onClose, onEdit }: Props) {
  const { data, profile } = useApp();
  const { t } = useI18n();
  const change = useChange();
  const list = lastUsedFirst(data, profile);
  return (
    <Sheet title={t('prod.pick')} onClose={onClose}>
      <div className={css.stack}>
        {list.map((p) => (
          <Button key={p} wide onClick={() => { change(p, false, onEdit); onClose(); }}>{t(`prod.did.${p}`)}</Button>
        ))}
        {list.filter((p) => p === 'cup' || p === 'tampon').map((p) => (
          <Button key={`out-${p}`} variant="plain" onClick={() => { change(p, true); onClose(); }}>
            {t('prod.takeOut', { name: t(`prod.${p}`) })}
          </Button>
        ))}
      </div>
    </Sheet>
  );
}

export const ChangeSheet = (props: Props) => <Strings need={['prod']}><Buttons {...props} /></Strings>;
