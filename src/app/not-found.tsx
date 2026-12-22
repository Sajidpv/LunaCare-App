'use client';

import Link from 'next/link';
import { buttonClass } from '@/components/ui';
import { useI18n } from '@/i18n';

export default function NotFound() {
  const { t } = useI18n();
  return (
    <>
      <h1 className="title">{t('notfound.title')}</h1>
      <p><Link href="/" className={buttonClass()}>{t('notfound.back')}</Link></p>
    </>
  );
}
