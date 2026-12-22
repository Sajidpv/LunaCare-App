'use client';

/* Saving periods: every path goes through planSave, with its questions. */
import { useState, type ReactNode } from 'react';
import { useI18n } from '@/i18n';
import { periodLength } from '@/lib/cycle/estimate';
import { planSave, type SavePlan } from '@/lib/cycle/periods';
import { emptyLog } from '@/lib/daily';
import { formatDate } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { Op } from '@/lib/store';
import type { Period } from '@/lib/types';
import { getStore } from '@/lib/useStore';
import { useApp } from './AppShell';
import { Actions, Button, Confirm, Sheet } from './ui';

type Ready = Extract<SavePlan, { kind: 'save' | 'merge' }>;
type Question =
  | { kind: 'merge'; plan: Ready; message: string; done?: () => void }
  | { kind: 'close'; candidate: Period; other: Period; message: string; done?: () => void };

export function usePeriodSave(): {
  /** Returns an error text if the dates cannot be saved. `done` runs once something is stored, which may be after a question. */
  save: (candidate: Period, message: string, done?: () => void) => string | undefined;
  dialogs: ReactNode;
} {
  const { profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const [question, setQuestion] = useState<Question | null>(null);

  const mine = () => getStore().getSnapshot().data.periods.filter((p) => p.profileId === profile.id);

  const store = (plan: Ready, message: string, done?: () => void) => {
    const ops: Op[] = [plan.period, ...plan.closed].map((value) => ({ put: { kind: 'periods', value } }));
    for (const id of plan.removeIds) ops.push({ remove: { kind: 'periods', id } });
    run(ops, plan.closed.length ? `${message}. ${t('period.autoClosed')}` : message);
    done?.();
  };

  const attempt = (candidate: Period, message: string, done?: () => void, tooClose?: 'same' | 'separate') => {
    const periods = mine();
    const plan = planSave(periods, candidate, {
      today,
      periodLength: periodLength(periods, profile),
      tooClose,
    });
    if (plan.kind === 'error') return t(`period.${plan.reason}`);
    if (plan.kind === 'tooClose') setQuestion({ kind: 'close', candidate, other: plan.other, message, done });
    else if (plan.kind === 'merge') setQuestion({ kind: 'merge', plan, message, done });
    else store(plan, message, done);
    return undefined;
  };

  const close = () => setQuestion(null);
  const answer = (tooClose: 'same' | 'separate') => {
    if (question?.kind !== 'close') return;
    close();
    attempt(question.candidate, question.message, question.done, tooClose);
  };
  const spotting = () => {
    if (question?.kind !== 'close') return;
    const date = question.candidate.start;
    const log = getStore().getSnapshot().data.logs.find((l) => l.profileId === profile.id && l.date === date);
    close();
    run(
      [{ put: { kind: 'logs', value: { ...(log ?? emptyLog(newId(), profile.id, date)), flow: 'spotting' } } }],
      t('today.noted'),
    );
    question.done?.();
  };

  let dialogs: ReactNode = null;
  if (question?.kind === 'merge') {
    dialogs = (
      <Confirm
        title={t('period.joinTitle')}
        body={t('period.join', { date: formatDate(question.plan.period.start, lang) })}
        confirm={t('period.joinYes')}
        onClose={close}
        onConfirm={() => {
          close();
          store(question.plan, question.message, question.done);
        }}
      />
    );
  } else if (question) {
    dialogs = (
      <Sheet title={t('period.closeTitle')} onClose={close}>
        <p>{t('period.close', { date: formatDate(question.other.start, lang) })}</p>
        <Actions>
          <Button onClick={() => answer('same')}>{t('period.same')}</Button>
          <Button onClick={() => answer('separate')}>{t('period.separate')}</Button>
          <Button onClick={spotting}>{t('period.spotting')}</Button>
        </Actions>
      </Sheet>
    );
  }

  return { save: (candidate, message, done) => attempt(candidate, message, done), dialogs };
}
