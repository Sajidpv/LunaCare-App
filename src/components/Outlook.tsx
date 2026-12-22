'use client';

/* "Next cycle" and "Estimated ovulation", by the same rules as the calendar's estimates. */
import { Strings, useI18n } from '@/i18n';
import { periodsSinceRestart } from '@/lib/cycle/common';
import { estimate, forecast } from '@/lib/cycle/estimate';
import { status } from '@/lib/cycle/status';
import { diffDays, formatDate } from '@/lib/dates';
import type { Chance } from '@/lib/cycle/chance';
import { nextWords } from '@/lib/nextText';
import { useApp } from './AppShell';
import css from './app.module.css';
import { ChanceNotes, levelKey, NoLevel, useChance } from './Chance';
import { cx } from './ui';

function NoDates() {
  const { t } = useI18n();
  return <p>{t('contra.noDates')}</p>;
}

export function Outlook() {
  const { profile } = useApp();
  return profile.contra ? <Strings need={['contra']}><Cards /></Strings> : <Cards />;
}

function Cards() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const daily = useChance();
  const mine = data.periods.filter((p) => p.profileId === profile.id);
  const state = status(mine, profile, today);
  const has = periodsSinceRestart(mine, profile).length > 0;
  const pregnant = profile.stage === 'pregnant';
  const window = has ? forecast(estimate(mine, profile), today)?.windows[0] : undefined;

  const next = () => {
    if (pregnant) return <p>{t('outlook.pregnant')}</p>;
    if (!has) return <p>{t('outlook.noData')}</p>;
    if (estimate(mine, profile).noDates) return <Strings need={['contra']}><NoDates /></Strings>;
    if (!window) return <p>{t('outlook.lapsed')}</p>;
    if (state.kind === 'late') return <p>{t('outlook.late')}</p>;
    const days = diffDays(window.center, today);
    return (
      <>
        <p><strong>{t('next.around', nextWords(window, lang))}</strong></p>
        <p>{t('next.could', nextWords(window, lang))} {t('next.lasts', { n: estimate(mine, profile).p })}</p>
        <p>{state.kind === 'due' || days <= 0 ? t('outlook.anyDay') : days === 1 ? t('status.tomorrow') : t('status.inDays', { days })}</p>
      </>
    );
  };

  const ovulation = (value: Chance) => {
    if (!value.show) return <NoLevel reason={value.reason} />;
    return (
      <>
        <p><strong>{t('chance.date', { date: formatDate(value.ovulation, lang) })}</strong></p>
        <p>{t('chance.today', { level: t(levelKey(value, value.on(today)!)) })}</p>
        <ChanceNotes value={value} />
      </>
    );
  };

  return (
    <>
      <section className={cx(css.section, css.panel)} data-testid="next-cycle">
        <h2 className="heading">{t('outlook.next')}</h2>
        {next()}
      </section>
      {daily && (
        <section className={cx(css.section, css.panel)} data-testid="ovulation">
          <h2 className="heading">{daily.show && daily.cycleOnly ? t('contra.cycleTitle') : t('outlook.ovulation')}</h2>
          {ovulation(daily)}
        </section>
      )}
    </>
  );
}
