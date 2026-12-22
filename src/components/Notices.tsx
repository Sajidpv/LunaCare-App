'use client';

import Link from 'next/link';
import { useSyncExternalStore } from 'react';
import { Strings, useI18n } from '@/i18n';
import { clash } from '@/lib/cycle/clash';
import { flags, visibleFlags } from '@/lib/cycle/flags';
import { itemsFor } from '@/lib/daily';
import { diffDays, formatDate, formatRange, formatTime, timeLocal, todayLocal } from '@/lib/dates';
import { isInApp, isStandalone } from '@/lib/device';
import { isLow } from '@/lib/kit';
import { visitNotice } from '@/lib/visits';
import { getStore } from '@/lib/useStore';
import { useApp } from './AppShell';
import css from './app.module.css';
import { CupCard, PackNotices, ProductStatus } from './lazy';
import { Button, buttonClass, cx } from './ui';

interface Notice {
  id: string;
  signature: string;
  title: string;
  body: string;
  href?: string;
}

const installable = () => !isStandalone() && !isInApp();

export function Notices() {
  const { profile } = useApp();
  return profile.contra ? <Strings need={['contra']}><List /></Strings> : <List />;
}

function List() {
  const { data, prefs, profile, today } = useApp();
  const { t, lang } = useI18n();
  const periods = data.periods.filter((p) => p.profileId === profile.id);
  const canInstall = useSyncExternalStore(() => () => {}, installable, () => false);

  const fromFlags: Notice[] = visibleFlags(flags(profile, data.periods, data.logs, today), profile.dismissed)
    .sort((a, b) => ['now', 'soon', 'mention'].indexOf(a.level) - ['now', 'soon', 'mention'].indexOf(b.level))
    .map((f) => ({ id: `flag:${f.id}`, signature: f.signature, title: t(`flag.${f.level}`), body: t(`flag.${f.id}`) }));

  const now = timeLocal();
  const medicine: Notice[] = itemsFor(data, profile, today, today)
    .flatMap((row) => (row.type === 'dose' && !row.taken && !row.skipped && row.time <= now ? [row] : []))
    .map((row) => ({
      id: `med:${row.medicine.id}:${row.time}`,
      signature: today,
      title: t('notice.medicine'),
      body: t('notice.medicineBody', { name: row.medicine.name, time: formatTime(row.time, lang) }),
      href: '/kit/',
    }));

  const stock: Notice[] = data.items
    .filter((i) => i.profileId === profile.id && isLow(i))
    .map((i) => ({
      id: `stock:${i.id}`,
      signature: String(i.stock),
      title: t('notice.stock'),
      body: t('notice.stockBody', { name: i.name, n: i.stock! }),
      href: '/kit/',
    }));

  const due = visitNotice(data, profile.id, today);
  const visit: Notice[] = due
    ? [{
        id: 'visit:next',
        signature: `${due.date}${due.tests ? ':tests' : ''}`,
        title: t('notice.visit'),
        body: [t('notice.visitBody', { date: formatDate(due.date, lang) }), due.tests ? t('notice.visitTests') : ''].join(' ').trim(),
        href: '/visits/',
      }]
    : [];

  const fromPlans: Notice[] = data.plans
    .filter((p) => p.profileId === profile.id && p.end >= today && clash(p, periods, profile, today).result === 'likely')
    .map((p) => ({
      id: `clash:${p.id}`,
      signature: `${p.start} ${p.end}`,
      title: p.title,
      body: `${formatRange(p.start, p.end, lang)}. ${t('clash.likely')}.`,
    }));

  const lastSaved = todayLocal(new Date(prefs.lastBackupAt ?? profile.createdAt));
  const backup: Notice[] =
    periods.length && diffDays(today, lastSaved) > 60
      ? [{ id: 'backup', signature: today.slice(0, 7), title: t('notice.backup'), body: t('notice.backupBody'), href: '/settings/#backup' }]
      : [];
  const install: Notice[] =
    periods.length && canInstall
      ? [{ id: 'install', signature: '1', title: t('notice.install'), body: t('notice.installBody'), href: '/settings/#install' }]
      : [];

  const notices = [...fromFlags, ...medicine, ...stock, ...visit, ...fromPlans, ...backup, ...install]
    .filter((n) => profile.dismissed[n.id] !== n.signature)
    .slice(0, 2);
  // A cup or tampon still in comes just below the doctor flags and cannot be dismissed.
  const mine = data.ticks.some((x) => x.profileId === profile.id && x.product);
  const tracked = mine || !!profile.products?.using.length;
  const packs = data.items.some((i) => i.profileId === profile.id && i.when === 'pack' && !i.archived);
  const card = notices.length < 2 && !!profile.products?.using.includes('pad') && !profile.products.using.includes('cup');
  const flagged = notices.filter((n) => n.id.startsWith('flag:'));

  const dismiss = (n: Notice) =>
    void getStore().commit([
      { put: { kind: 'profiles', value: { ...profile, dismissed: { ...profile.dismissed, [n.id]: n.signature } } } },
    ]);

  const render = (n: Notice) => (
    <div key={n.id} className={cx(css.panel, css.warnPanel)} data-notice={n.id.split(':')[0]}>
      <h2 className="heading">{n.title}</h2>
      <p>{n.body}</p>
      <div className={css.links}>
        {n.href && <Link href={n.href} className={buttonClass()}>{t('notice.open')}</Link>}
        <Button variant="plain" onClick={() => dismiss(n)}>{t('action.dismiss')}</Button>
      </div>
    </div>
  );
  if (!notices.length && !tracked && !card && !packs) return null;

  return (
    <div className={cx(css.section, css.stack)}>
      {flagged.map(render)}
      {tracked && <ProductStatus />}
      {packs && <PackNotices />}
      {notices.slice(flagged.length).map(render)}
      {card && <CupCard />}
    </div>
  );
}
