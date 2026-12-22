'use client';

/* At the top of Kit's supplies: what she uses, the boil and replacement rows, the guide. */
import Link from 'next/link';
import { Strings, useI18n } from '@/i18n';
import { formatDate } from '@/lib/dates';
import { boilDue, cupMode, replaceSoon } from '@/lib/products';
import { getStore } from '@/lib/useStore';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Button, buttonClass, cx } from '../ui';
import { WhatIUse } from './WhatIUse';

export function GuideLink() {
  const { profile, today } = useApp();
  const { t } = useI18n();
  const full = cupMode(profile, today) === 'full' || profile.stage === 'pregnant';
  return <Link href="/cup/" className={buttonClass('plain')}>{t(full ? 'prod.guideCup' : 'prod.guideTeen')}</Link>;
}

function Rows() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const products = profile.products;
  const using = products?.using ?? [];
  const replace = using.flatMap((p) => {
    const date = p === 'cup' ? products?.cup?.replaceOn : p === 'cloth' || p === 'underwear' ? products?.washable?.[p]?.replaceOn : undefined;
    return replaceSoon(date, today) ? [{ p, date: date! }] : [];
  });
  return (
    <>
      <WhatIUse />
      {boilDue(data, profile, today) && (
        <div className={css.headRow} data-testid="boil">
          <span className={css.grow}>{t('prod.boil')}</span>
          <Button onClick={() => void getStore().commit([{ put: { kind: 'profiles', value: { ...profile, products: { ...products!, cup: { ...products!.cup, boiledOn: today } } } } }])}>
            {t('prod.boilDone')}
          </Button>
        </div>
      )}
      {replace.map(({ p, date }) => (
        <p key={p} className={cx(css.panel, css.warnPanel)}>{t('prod.replaceSoon', { name: t(`prod.${p}`), date: formatDate(date, lang) })}</p>
      ))}
      <GuideLink />
    </>
  );
}

export const KitProducts = () => <Strings need={['prod']}><Rows /></Strings>;
export const SettingsProducts = () => {
  const { prefs } = useApp();
  return (
    <>
      <WhatIUse />
      {/* In discreet mode the guide opens only from Kit. */}
      {!prefs.discreet && <Strings need={['prod']}><GuideLink /></Strings>}
    </>
  );
};
