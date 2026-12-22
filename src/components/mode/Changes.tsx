'use client';

import { useState } from 'react';
import { Strings, useI18n } from '@/i18n';
import { periChanges, type Value } from '@/lib/changes';
import { formatDate } from '@/lib/dates';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Button, cx } from '../ui';
import { useSymptomName } from '../useSymptomName';
import { Bars } from './Bars';

const LINES = ['peri.line.heavier', 'peri.line.heart', 'peri.line.hrt', 'peri.line.options', 'peri.pregnancy'] as const;

function View() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const name = useSymptomName();
  const [all, setAll] = useState(false);
  const facts = periChanges(data, profile, today);
  const rows = (list: Value[]) => list.map((x) => ({
    label: formatDate(x.date, lang, { day: 'numeric', month: 'short' }), value: x.value, text: t('peri.days', { n: x.value }),
  }));
  return (
    <section className={cx(css.section, css.panel)} data-testid="changes">
      <h2 className="heading">{t('peri.changes')}</h2>
      {!facts.gaps.length && !facts.bleed.length && !facts.symptoms.length && <p className={css.muted}>{t('peri.nothing')}</p>}
      {!!facts.gaps.length && <Bars title={t('peri.gaps')} rows={rows(facts.gaps)} />}
      {!!facts.bleed.length && <Bars title={t('peri.bleed')} rows={rows(facts.bleed)} />}
      {facts.symptoms.slice(0, all ? undefined : 8).map((s) => (
        <Bars key={s.id} title={t('peri.month', { name: name(s.id) })}
          rows={s.rows.map((r) => ({ label: formatDate(`${r.date}-01`, lang, { month: 'short' }), value: r.value, text: t('peri.days', { n: r.value }) }))} />
      ))}
      {facts.symptoms.length > 8 && <Button variant="plain" onClick={() => setAll(!all)}>{t(all ? 'action.showLess' : 'action.showAll')}</Button>}
      {facts.sleep !== undefined && <p>{t('peri.sleep', { n: facts.sleep })}</p>}
      {LINES.map((key) => <p key={key}>{t(key)}</p>)}
    </section>
  );
}

export const Changes = () => <Strings need={['mode', 'sym', 'chart', 'pages']}><View /></Strings>;
