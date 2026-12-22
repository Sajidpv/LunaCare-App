'use client';

/* Records signs and shows them back. It never combines them into a verdict. */
import { TopBar } from '@/components/TopBar';
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { LineChart, type Point } from '@/components/LineChart';
import { DeleteSigns } from '@/components/DeleteSigns';
import { OptInSheet } from '@/components/OptIn';
import Link from 'next/link';
import { Actions, Button, buttonClass, Choice, cx, Field, Multi, Select, Sheet, Stepper } from '@/components/ui';
import { useI18n, type Key, Strings } from '@/i18n';
import {
  cycleFacts, summary, tickMinutes, visibleContent, weekStartOf, type Content, type Week,
} from '@/lib/bodysigns';
import { emptyLog } from '@/lib/daily';
import { addDays, formatDate } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { Op } from '@/lib/store';
import { MEAL_HABITS, type CheckIn, type ISODate, type Level } from '@/lib/types';
import { LIMITS } from '@/lib/limits';

const LEVELS: Level[] = [0, 1, 2];

function CheckInSheet({ content, onClose }: { content: Content; onClose: () => void }) {
  const { data, profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const [week, setWeek] = useState(weekStartOf(today));
  const weeks = Array.from({ length: 12 }, (_, i) => addDays(weekStartOf(today), -7 * i));
  return (
    <Sheet title={t('signs.checkIn')} onClose={onClose}>
      <p className={css.muted}>{t('signs.checkInHint')}</p>
      <Select label={t('signs.week')} value={week} onChange={setWeek}
        options={weeks.map((w) => [w, t('signs.weekOf', { date: formatDate(w, lang) })] as const)} />
      {/* Remount per week, so the fields show that week's answers. */}
      <CheckInForm key={week} week={week} content={content} onClose={onClose}
        saved={data.checkins.find((c) => c.profileId === profile.id && c.weekStart === week)}
        save={(ops) => run(ops, t('today.noted'))} />
    </Sheet>
  );
}

function CheckInForm(props: {
  week: ISODate;
  content: Content;
  saved?: CheckIn;
  save: (ops: Op[]) => void;
  onClose: () => void;
}) {
  const { data, profile, today } = useApp();
  const { t } = useI18n();
  const { week, content, saved } = props;
  // Weight has one home: the day log. This week writes today; an earlier week writes its Sunday.
  const weightDate = week === weekStartOf(today) ? today : addDays(week, 6);
  const dayLog = data.logs.find((l) => l.profileId === profile.id && l.date === weightDate);

  const [signs, setSigns] = useState(saved?.signs ?? {});
  const [sleepy, setSleepy] = useState(saved?.sleepy);
  const [meals, setMeals] = useState(saved?.meals ?? []);
  const [otherMin, setOtherMin] = useState(saved?.otherMin);
  const [strength, setStrength] = useState(saved?.strengthDays);
  const [weight, setWeight] = useState(dayLog?.weightKg?.toString() ?? '');
  const [waist, setWaist] = useState(saved?.waistCm?.toString() ?? '');
  const [errors, setErrors] = useState<{ weight?: string; waist?: string }>({});
  const listed = tickMinutes(data, profile.id, week);

  const submit = () => {
    const bad: typeof errors = {};
    const read = (key: 'weight' | 'waist', value: string, [min, max]: readonly number[]) => {
      if (value.trim() === '') return undefined;
      const n = Number(value);
      if (!Number.isFinite(n) || n < min || n > max) bad[key] = t('log.range', { min, max });
      return n;
    };
    const kg = content.weight ? read('weight', weight, LIMITS.weightKg) : undefined;
    const cm = content.waist ? read('waist', waist, LIMITS.waistCm) : undefined;
    setErrors(bad);
    if (Object.keys(bad).length) return;

    const next: CheckIn = {
      // Answers to questions that are not shown now are kept.
      ...(saved ?? { id: newId(), profileId: profile.id, weekStart: week }),
      signs,
      meals,
    };
    if (sleepy !== undefined) next.sleepy = sleepy;
    else delete next.sleepy;
    if (otherMin !== undefined) next.otherMin = otherMin;
    else delete next.otherMin;
    if (strength !== undefined) next.strengthDays = strength;
    else delete next.strengthDays;
    if (content.waist) {
      if (cm !== undefined) next.waistCm = cm;
      else delete next.waistCm;
    }
    const ops: Op[] = [{ put: { kind: 'checkins', value: next } }];
    if (content.weight && kg !== dayLog?.weightKg) {
      const value = { ...(dayLog ?? emptyLog(newId(), profile.id, weightDate)) };
      if (kg === undefined) delete value.weightKg;
      else value.weightKg = kg;
      ops.push({ put: { kind: 'logs', value } });
    }
    props.save(ops);
    props.onClose();
  };

  return (
    <>
      {content.signs.map((sign) => (
        <Choice
          key={sign}
          label={t(`signs.${sign}`)}
          hint={sign === 'acne' ? t('signs.relative') : t(`signs.${sign}Hint`)}
          clearable
          value={signs[sign]}
          onChange={(v) => {
            const next = { ...signs };
            if (v === undefined) delete next[sign];
            else next[sign] = v;
            setSigns(next);
          }}
          options={LEVELS.map((l) => [l, t(`signs.level${l}`)] as const)}
        />
      ))}
      <Choice label={t('signs.sleepy')} clearable value={sleepy} onChange={setSleepy}
        options={LEVELS.map((l) => [l, t(`signs.sleepy${l}`)] as const)} />
      {content.meals && (
        <Multi label={t('signs.meals')} value={meals} onChange={setMeals}
          options={MEAL_HABITS.map((m) => [m, t(`signs.meal.${m}`)] as const)} />
      )}
      <div>
        <Stepper label={t('signs.otherMin')} value={otherMin} onChange={setOtherMin} step={10} min={0} max={3000} />
        {listed > 0 && <p className={css.muted}>{t('signs.listMin', { n: listed })}</p>}
      </div>
      {content.meals && (
        <Stepper label={t('signs.strength')} value={strength} onChange={setStrength} step={1} min={0} max={7} />
      )}
      {content.weight && (
        <Field label={t('signs.weight')} inputMode="decimal" value={weight} error={errors.weight} onChange={(e) => setWeight(e.target.value)} />
      )}
      {content.waist && (
        <Field label={t('signs.waist')} inputMode="decimal" value={waist} error={errors.waist} onChange={(e) => setWaist(e.target.value)} />
      )}
      <Actions>
        <Button onClick={props.onClose}>{t('action.close')}</Button>
        <Button variant="primary" onClick={submit}>{t('action.save')}</Button>
      </Actions>
    </>
  );
}

function Grid({ weeks, content }: { weeks: Week[]; content: Content }) {
  const { t, lang } = useI18n();
  const [table, setTable] = useState(false);
  const level = (v: Level | undefined, key: 'level' | 'sleepy') =>
    v === undefined ? undefined : { share: v / 2, text: t(`signs.${key}${v}`) };
  const number = (v: number | undefined, full: number) =>
    v === undefined ? undefined : { share: Math.min(1, v / full), text: String(v) };

  type Cell = { share: number; text: string } | undefined;
  const rows: { label: Key; cells: Cell[] }[] = [
    ...content.signs.map((s) => ({ label: `signs.${s}` as Key, cells: weeks.map((w) => level(w.checkIn?.signs[s], 'level')) })),
    { label: 'signs.row.sleepy', cells: weeks.map((w) => level(w.checkIn?.sleepy, 'sleepy')) },
    // Bars are scaled to her own largest week, never to a target.
    { label: 'signs.row.movement', cells: weeks.map((w) => number(w.movement, Math.max(1, ...weeks.map((x) => x.movement ?? 0)))) },
    ...(content.meals
      ? [
          { label: 'signs.row.strength' as Key, cells: weeks.map((w) => number(w.checkIn?.strengthDays, 7)) },
        ]
      : []),
    { label: 'signs.row.sleep', cells: weeks.map((w) => number(w.sleepH, 12)) },
    { label: 'signs.row.mood', cells: weeks.map((w) => number(w.moodDays || undefined, 7)) },
  ];
  const habits = (w: Week) => w.checkIn?.meals.map((m) => t(`signs.meal.${m}`)).join(', ') || '';
  const short = (d: ISODate) => formatDate(d, lang, { day: 'numeric', month: 'short' });
  const newest = [...weeks.keys()].reverse().filter((i) => rows.some((r) => r.cells[i]) || habits(weeks[i]));

  return (
    <section className={css.section}>
      <div className={css.headRow}>
        <h2 className="heading">{t('signs.last12')}</h2>
        <Button variant="plain" onClick={() => setTable(!table)}>{t(table ? 'cycles.chart' : 'cycles.table')}</Button>
      </div>
      {table ? (
        <>
          {!newest.length && <p className={css.muted}>{t('signs.blank')}</p>}
          {newest.map((i) => (
            <table className={css.table} key={weeks[i].start}>
              <caption className="heading">{t('signs.weekOf', { date: short(weeks[i].start) })}</caption>
              <tbody>
                {rows.filter((r) => r.cells[i]).map((r) => (
                  <tr key={r.label}><th scope="row">{t(r.label)}</th><td>{r.cells[i]!.text}</td></tr>
                ))}
                {content.meals && habits(weeks[i]) && (
                  <tr><th scope="row">{t('signs.row.meals')}</th><td>{habits(weeks[i])}</td></tr>
                )}
              </tbody>
            </table>
          ))}
        </>
      ) : (
        <>
          {rows.map((r) => (
            <div key={r.label} className={css.signRow}>
              <span className="small">{t(r.label)}</span>
              <div
                className={css.cells}
                role="img"
                aria-label={[t(r.label), ...r.cells.map((c, i) => `${short(weeks[i].start)}: ${c?.text ?? t('signs.blank')}`)].join('. ')}
              >
                {r.cells.map((c, i) => (
                  <span key={weeks[i].start} className={css.cell}>
                    {c && <span style={{ height: `${c.share * 100}%` }} />}
                  </span>
                ))}
              </div>
            </div>
          ))}
          <p className={cx('small', css.muted)}>{short(weeks[0].start)} – {short(weeks[11].start)}</p>
        </>
      )}
    </section>
  );
}

function CycleCard({ teen }: { teen: boolean }) {
  const { data, profile, today } = useApp();
  const { t } = useI18n();
  const facts = cycleFacts(data.periods, profile, today);
  const lines: string[] = [];
  if (!teen && !facts.hormonal) {
    lines.push(t('signs.cycleCount', { n: facts.cycles }));
    if (facts.longest !== undefined) {
      lines.push(t('signs.longest', { n: facts.longest }), t('signs.under21', { n: facts.under21 }), t('signs.over35', { n: facts.over35 }));
    }
  }
  if (facts.sinceLast !== undefined) lines.push(t('signs.sinceLast', { n: facts.sinceLast }));
  return (
    <section className={css.section}>
      <h2 className="heading">{t('signs.cycles')}</h2>
      {!teen && facts.hormonal && <p>{t('signs.hormonal')}</p>}
      {!!lines.length && (
        <ul className={css.list}>
          {lines.map((line) => <li key={line} className={css.row}>{line}</li>)}
        </ul>
      )}
      <p className={cx('small', css.muted)}>
        {t(teen ? 'signs.teenCycle' : facts.fullYear ? 'signs.ruleYear' : 'signs.rule')}
      </p>
    </section>
  );
}

function SeeDoctor({ teen }: { teen: boolean }) {
  const { t } = useI18n();
  return (
    <section className={css.section}>
      <h2 className="heading">{t('signs.doctorTitle')}</h2>
      <ul>
        {([1, 2, 3, 4] as const).map((n) => <li key={n}>{t(`signs.doctor${n}`)}</li>)}
        <li><strong>{t('signs.doctorSoon')}</strong></li>
        {teen && <li>{t('signs.doctorTeen')}</li>}
      </ul>
      <p>{t('signs.helpline')}</p>
      <a href="tel:14416" className={buttonClass()}>{t('signs.call14416')}</a>
    </section>
  );
}

function Signs() {
  const { data, profile, today, run } = useApp();
  const { t } = useI18n();
  const [optIn, setOptIn] = useState(false);
  const [checking, setChecking] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const content = visibleContent(profile, today);
  const title = <TopBar title={t('signs.title')} parent="/cycles/" />;

  // The gate is here, so a direct link shows no more than the menu does.
  if (content.mode === 'off') {
    return (
      <>
        {title}
        <p>{t('signs.offIntro')}</p>
        <div className={css.section}>
          <Button onClick={() => setOptIn(true)}>{t('signs.entry')}</Button>
        </div>
        {optIn && <OptInSheet onClose={() => setOptIn(false)} />}
      </>
    );
  }
  if (content.mode === 'pregnant') {
    return (
      <>
        {title}
        <p className={css.panel}>{t('signs.pregnant')}</p>
      </>
    );
  }

  const teen = content.mode === 'teen';
  const weeks = summary(data, profile.id, today);
  const thisWeek = weeks[weeks.length - 1];
  const points = (read: (w: Week) => number | undefined): Point[] =>
    weeks.flatMap((w) => {
      const value = read(w);
      return value === undefined ? [] : [{ date: w.start, value }];
    });
  const turnOff = () =>
    run([{ put: { kind: 'profiles', value: { ...profile, bodySigns: { ...profile.bodySigns!, enabled: false } } } }], t('signs.turnedOff'));

  return (
    <>
      {title}
      <p className={css.lead}>{t('signs.condition')}</p>
      <p className={css.section}>{t(teen ? 'signs.teenIntro' : 'signs.keeps')}</p>
      <div className={css.columns}>
        <div>
          <section className={cx(css.section, css.panel)}>
            <h2 className="heading">{t('signs.checkIn')}</h2>
            <p className={css.muted}>{t('signs.checkInHint')}</p>
            <Button variant="primary" wide onClick={() => setChecking(true)}>
              {t(thisWeek.checkIn ? 'signs.checkInEdit' : 'signs.checkInStart')}
            </Button>
          </section>
          <Grid weeks={weeks} content={content} />
          {content.weight && <LineChart name={t('signs.weight')} points={points((w) => w.weightKg)} gap={7} />}
          {content.waist && <LineChart name={t('signs.waist')} points={points((w) => w.checkIn?.waistCm)} gap={7} />}
        </div>
        <div>
          <CycleCard teen={teen} />
          <div className={cx(css.section, css.links)}>
            <Link href="/food/" className={buttonClass()}>{t('signs.food')}</Link>
            <Link href="/movement/" className={buttonClass()}>{t('signs.movement')}</Link>
            <Link href="/kit/" className={buttonClass()}>{t('nav.medicines')}</Link>
          </div>
          <SeeDoctor teen={teen} />
          <section className={css.section}>
            {!teen && <p>{t('signs.noBest')}</p>}
            <p className={css.muted}>{t('signs.other')}</p>
          </section>
          <div className={css.section}>
            <Button variant="plain" onClick={() => setOptIn(true)}>{t('action.edit')}</Button>
            <Button variant="plain" onClick={turnOff}>{t('signs.turnOff')}</Button>
            <Button variant="plain" onClick={() => setDeleting(true)}>{t('signs.delete')}</Button>
          </div>
        </div>
      </div>
      {checking && <CheckInSheet content={content} onClose={() => setChecking(false)} />}
      {optIn && <OptInSheet onClose={() => setOptIn(false)} />}
      {deleting && <DeleteSigns onClose={() => setDeleting(false)} />}
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['pages', 'extra']}>
      <Signs />
    </Strings>
  );
}
