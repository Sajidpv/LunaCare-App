'use client';

/* A built-in symptom is translated; one she wrote herself is shown as written. */
import { useI18n } from '@/i18n';
import { SYMPTOMS, type SymptomId } from '@/lib/types';

export function useSymptomName() {
  const { t } = useI18n();
  return (id: string) => ((SYMPTOMS as readonly string[]).includes(id) ? t(`symptom.${id as SymptomId}`) : id);
}
