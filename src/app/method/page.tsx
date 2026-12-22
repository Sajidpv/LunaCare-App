'use client';

import { MethodPage } from '@/components/lazy';
import { Strings } from '@/i18n';

export default function Page() {
  return (
    <Strings need={['contra']}>
      <MethodPage />
    </Strings>
  );
}
