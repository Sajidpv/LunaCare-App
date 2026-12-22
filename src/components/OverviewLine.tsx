'use client';

/* One person's next estimate or status, for the profile switcher. */
import { Strings, useI18n } from '@/i18n';
import { health } from '@/lib/health';
import { HEALTH_ICONS } from './Health';
import { estimate } from '@/lib/cycle/estimate';
import { status } from '@/lib/cycle/status';
import { formatDate } from '@/lib/dates';
import { awaitingFirst } from '@/lib/family';
import { outlook } from '@/lib/firstPeriod';
import { nextWords } from '@/lib/nextText';
import type { Profile } from '@/lib/types';
import { useApp } from './AppShell';
import css from './app.module.css';
import { useOutlookText } from './outlookText';

/** The level only; the reasons are on that person's own Today. */
function Level({ profile }: { profile: Profile }) {
  const { data, today } = useApp();
  const { t } = useI18n();
  const { level } = health(data, profile, today);
  const Icon = HEALTH_ICONS[level];
  return (
    <span className={css.sub} data-testid="overview-health">
      <Icon size={16} strokeWidth={1.75} aria-hidden /> {t(`health.${level}`)}
    </span>
  );
}

export function OverviewLine({ profile }: { profile: Profile }) {
  const { data, today } = useApp();
  const { t, lang } = useI18n();
  const outlookText = useOutlookText();
  let text: string;
  let could: string | undefined;
  if (awaitingFirst(data, profile)) text = outlookText(outlook(profile, today));
  else {
    const state = status(data.periods.filter((p) => p.profileId === profile.id), profile, today);
    switch (state.kind) {
      case 'pregnant':
        text = state.progress?.valid
          ? `${t('status.pregnant', { week: state.progress.week, day: state.progress.day })}. ${t('preg.due', { date: formatDate(state.progress.dueDate, lang) })}`
          : t('stage.pregnant');
        break;
      case 'upcoming': text = t('next.around', nextWords(state.window, lang));
        could = `${t('next.could', nextWords(state.window, lang))} ${t('next.lasts', { n: estimate(data.periods.filter((p) => p.profileId === profile.id), profile).p })}`;
        break;
      case 'due': text = t('family.due', nextWords(state.window, lang)); break;
      case 'bleeding': text = t('status.bleeding', { day: state.day }); break;
      case 'confirmEnd': text = t('family.confirmEnd'); break;
      case 'lapsed': text = t('family.lapsed', { days: state.days }); break;
      case 'late': text = state.days === 1 ? t('status.lateOne') : t('status.late', { days: state.days }); break;
      default: text = t('family.noDates');
    }
  }
  return (
    <>
      <span className={css.sub} data-testid="overview">{text}</span>
      {could && <span className={css.sub}>{could}</span>}
      <Strings need={['ux']}><Level profile={profile} /></Strings>
    </>
  );
}
