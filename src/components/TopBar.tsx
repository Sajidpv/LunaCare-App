'use client';

/* The bar of every page that is not a tab: back, the page's name, and Hide. */
import { ArrowLeft } from 'lucide-react';
import { useRouter } from 'next/navigation';
import { useEffect, useRef, type ReactNode } from 'react';
import { useI18n } from '@/i18n';
import { canGoBack } from '@/lib/nav';
import { useApp } from './AppShell';
import css from './app.module.css';
import { Button, cx } from './ui';

export function TopBar(props: { title: ReactNode; parent?: string; onBack?: () => void }) {
  const { data, profile, hide } = useApp();
  const { t } = useI18n();
  const router = useRouter();
  const heading = useRef<HTMLHeadingElement>(null);
  const name = typeof props.title === 'string' ? props.title : '';
  // A screen reader starts at the name of the new page.
  useEffect(() => heading.current?.focus({ preventScroll: true }), [name]);
  const back = () => (canGoBack() ? router.back() : router.replace(props.parent ?? '/'));
  return (
    <header className={css.topBar} data-noprint>
      <Button variant="icon" aria-label={t('action.back')} onClick={props.onBack ?? back}>
        <ArrowLeft size={22} strokeWidth={1.75} aria-hidden />
      </Button>
      <div className={css.grow}>
        <h1 ref={heading} tabIndex={-1} className={cx('title', css.topTitle)}>{props.title}</h1>
        {data.profiles.length > 1 && <span className={css.sub}>{profile.name}</span>}
      </div>
      <Button variant="plain" onClick={hide}>{t('hide.button')}</Button>
    </header>
  );
}
