'use client';

/* Asked once, when private notes are first turned on without a PIN. */
import { useRouter } from 'next/navigation';
import { useI18n } from '@/i18n';
import { getStore, useStore } from '@/lib/useStore';
import type { Profile } from '@/lib/types';
import { Actions, Button, Sheet } from '../ui';

/** `ask` is false once she has answered, or with a PIN already on. */
export function usePinAsk() {
  const { pinEnabled } = useStore();
  return (profile: Profile) => !pinEnabled && !profile.dismissed.pinAsk;
}

export const markPinAsked = (profile: Profile): Profile =>
  ({ ...profile, dismissed: { ...profile.dismissed, pinAsk: '1' } });

export const save = (profile: Profile) => void getStore().commit([{ put: { kind: 'profiles', value: profile } }]);

export function PinAsk({ onClose }: { onClose: () => void }) {
  const { t } = useI18n();
  const router = useRouter();
  return (
    <Sheet title={t('contra.pin')} onClose={onClose}>
      <p>{t('contra.pinScope')}</p>
      <Actions>
        <Button onClick={onClose}>{t('ec.notNow')}</Button>
        <Button variant="primary" onClick={() => { onClose(); router.push('/settings/#privacy'); }}>{t('contra.setPin')}</Button>
      </Actions>
    </Sheet>
  );
}
