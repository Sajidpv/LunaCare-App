'use client';

/* Shared by Food and Movement. The gate is here, so a direct link shows no more than the menu. */
import Link from 'next/link';
import type { ReactNode } from 'react';
import { TopBar } from './TopBar';
import { useI18n, type Key } from '@/i18n';
import { visibleContent, type Mode } from '@/lib/bodysigns';
import { useApp } from './AppShell';
import css from './app.module.css';
import { buttonClass } from './ui';

export function Guide(props: { title: Key; children: (mode: Extract<Mode, 'adult' | 'teen'>) => ReactNode }) {
  const { profile, today } = useApp();
  const { t } = useI18n();
  const { mode } = visibleContent(profile, today);
  return (
    <>
      <TopBar title={t(props.title)} parent="/signs/" />
      {mode === 'pregnant' ? (
        <p className={css.panel}>{t('signs.pregnant')}</p>
      ) : mode === 'off' ? (
        <p>{t('signs.offIntro')}</p>
      ) : (
        props.children(mode)
      )}
      <div className={css.section}>
        <Link href="/signs/" className={buttonClass()}>{t('signs.open')}</Link>
      </div>
    </>
  );
}
