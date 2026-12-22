'use client';

/* The summary she takes to a doctor: her own records, in the language she picks. */
import Link from 'next/link';
import { TopBar } from '@/components/TopBar';
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { CareOptions, CareSummary, NO_CARE } from '@/components/CareSummary';
import { medicineDetail } from '@/components/medicineText';
import { Button, buttonClass, Choice, cx, Field, Switch } from '@/components/ui';
import { Strings, translate, useI18n, useLoaded, type Key, type Lang, type Params } from '@/i18n';
import { isMinor } from '@/lib/age';
import { isTeen, visibleContent } from '@/lib/bodysigns';
import { formatDate, formatTime } from '@/lib/dates';
import { SYMPTOMS, type SymptomId } from '@/lib/types';
import { needsSym } from '@/lib/symptomIds';
import { doctorSummary, NO_EXTRAS, type SummaryOptions } from '@/lib/summary';

function Doctor() {
  const { data, profile, today } = useApp();
  const { t, lang: uiLang } = useI18n();
  const [lang, setLang] = useState<Lang>(uiLang);
  const [withName, setWithName] = useState(false);
  const [told, setTold] = useState(false);
  const [options, setOptions] = useState<SummaryOptions>(NO_EXTRAS);
  const [questions, setQuestions] = useState<string[]>();
  const packs = data.items.some((i) => i.profileId === profile.id && i.when === 'pack');
  const peri = !!profile.peri?.on && profile.stage === 'cycling';
  const amounts = data.ticks.some((x) => x.profileId === profile.id && x.amountMl !== undefined);
  const notes = !!profile.bodyNotes?.mucus || !!profile.bodyNotes?.basal;
  const priv = !!profile.contra || profile.showIntimacy;
  const ready = useLoaded(lang, ['core', 'pages', 'extra', 'care', ...(priv ? ['contra' as const] : []), ...(needsSym(data.logs) || peri ? ['sym' as const] : []),
    ...(peri || notes || packs ? ['mode' as const] : []), ...(amounts ? ['prod' as const] : [])]);
  // The switches are in the app's language, the page in the one she picks.
  const uiReady = useLoaded(uiLang, [...(priv ? ['contra' as const] : []), ...(peri || packs ? ['mode' as const] : []), ...(amounts ? ['prod' as const] : [])]);
  const [allSymptoms, setAllSymptoms] = useState(false);
  const [care, setCare] = useState(NO_CARE);
  const content = visibleContent(profile, today);
  const hasSigns = content.mode === 'adult' || content.mode === 'teen';
  const noWeight = isTeen(profile, today) || profile.stage === 'pregnant';

  // The page for the doctor uses plain medical words, whatever discreet mode says.
  const s = (key: Key, params?: Params) => translate(lang, key, params);
  const date = (d: string) => formatDate(d, lang, { day: 'numeric', month: 'short', year: 'numeric' });
  const facts = doctorSummary(data, profile, today, options);
  const list = questions ?? [s('doc.q1'), s('doc.q2'), s('doc.q3')];
  const toggle = (key: keyof SummaryOptions, label: Key) => (
    <Switch label={t(label)} checked={!!options[key]} onChange={(on) => setOptions({ ...options, [key]: on })} />
  );
  const values = (title: Key, rows: { date: string; value: string | number }[]) =>
    rows.length > 0 && (
      <>
        <h2 className="heading">{s(title)}</h2>
        <p>{rows.map((r) => `${date(r.date)}: ${r.value}`).join('; ')}</p>
      </>
    );

  return (
    <>
      <TopBar title={t('doc.title')} parent="/cycles/" />
      <div data-noprint>
        <section className={css.section}>
          <h2 className="heading">{t('doc.options')}</h2>
          <Choice label={t('doc.language')} value={lang} onChange={(v) => { if (v) { setLang(v); setQuestions(undefined); } }}
            options={[['en', 'English'], ['ml', 'മലയാളം']]} />
          <Switch label={t('doc.incName')} checked={withName} onChange={setWithName} />
          {toggle('measures', noWeight ? 'doc.temp' : 'doc.incMeasures')}
          {toggle('notes', 'doc.incNotes')}
          {profile.showIntimacy && profile.stage !== 'firstPeriods' && !isMinor(profile, today) && toggle('intimacy', 'doc.incIntimacy')}
          {profile.contra && profile.stage !== 'firstPeriods' && !isMinor(profile, today) && toggle('contra', 'doc.incContra')}
          {toggle('list', 'doc.incList')}
          {uiReady && packs && toggle('pill', 'pack.doc')}
          {uiReady && peri && toggle('peri', 'peri.doc')}
          {uiReady && amounts && toggle('cup', 'prod.docAmount')}
          {hasSigns && toggle('signs', 'doc.incSigns')}
          <CareOptions value={care} onChange={setCare} />
          <Link href="/visits/" className={buttonClass('plain')}>{t('nav.visits')}</Link>
          {hasSigns && options.signs && (
            <>
              <Switch label={t('doc.incTold')} checked={told} onChange={setTold} />
              {content.weight && toggle('signWeight', 'doc.incSignWeight')}
              {content.waist && toggle('signWaist', 'doc.incSignWaist')}
              {list.map((q, i) => (
                <Field key={i} label={t('doc.question', { n: i + 1 })} value={q} maxLength={200}
                  onChange={(e) => setQuestions(list.map((x, j) => (j === i ? e.target.value : x)))} />
              ))}
            </>
          )}
          <Button variant="primary" wide onClick={() => window.print()}>{t('doc.print')}</Button>
        </section>
      </div>

      {ready && (
        <article className={cx(css.section, css.sheetDoc)} lang={lang} data-testid="summary">
          <h2 className="title">{s('doc.title')}</h2>
          {withName && <p>{s('doc.name', { name: profile.name })}</p>}
          <p>{s('doc.made', { date: date(today) })}</p>
          <p>{facts.lastStart ? s('doc.lastPeriod', { date: date(facts.lastStart) }) : s('doc.noPeriods')}</p>
          {facts.rows.length > 0 && (
            <>
              <h2 className="heading">{s('doc.cycles', { n: facts.rows.length })}</h2>
              <table className={css.table}>
                <thead>
                  <tr>
                    {(['doc.colStart', 'doc.colLength', 'doc.colBleed', 'doc.colFlow', 'doc.colPain'] as const).map((k) => (
                      <th key={k} scope="col">{s(k)}</th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {facts.rows.map((r) => (
                    <tr key={r.start}>
                      <th scope="row">{date(r.start)}</th>
                      <td>{r.length ?? '–'}</td>
                      <td>{r.bleeding ?? '–'}</td>
                      <td>{r.flow ? s(`flow.${r.flow}`) : '–'}</td>
                      <td>{r.pain === undefined ? '–' : s(`pain.${r.pain}`)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {facts.range && <p>{s('doc.range', facts.range)}</p>}
            </>
          )}
          {facts.symptoms.length > 0 && (
            <>
              <h2 className="heading">{s('doc.symptoms')}</h2>
              <p>{facts.symptoms.slice(0, allSymptoms ? undefined : 8).map((x) => s('doc.symptomDays', { name: (SYMPTOMS as readonly string[]).includes(x.symptom) ? s(`symptom.${x.symptom as SymptomId}`) : x.symptom, n: x.days })).join('; ')}</p>
              {facts.symptoms.length > 8 && <Button variant="plain" data-noprint onClick={() => setAllSymptoms(!allSymptoms)}>{t(allSymptoms ? 'action.showLess' : 'action.showAll')}</Button>}
            </>
          )}
          {facts.medicines.length > 0 && (
            <>
              <h2 className="heading">{s('doc.medicines')}</h2>
              <ul>
                {facts.medicines.map((m) => (
                  <li key={m.id}>{[m.name, m.dose, m.times.map((x) => formatTime(x, lang)).join(', '), ...medicineDetail(m, s, lang)].filter(Boolean).join(', ')}</li>
                ))}
              </ul>
            </>
          )}
          {values('doc.temp', facts.temps.map((x) => ({ date: x.date, value: `${x.value} °C` })))}
          {facts.basal && <p>{s('body.basal')}. {s('body.caution')}</p>}
          {facts.mucus.length > 0 && (
            <>
              <h2 className="heading">{s('body.mucus')}</h2>
              <p>{s('body.caution')}</p>
              <p>{facts.mucus.map((r) => `${date(r.date)}: ${s(`mucus.${r.value}`)}`).join('; ')}</p>
            </>
          )}
          {values('prod.docAmountTitle', facts.cupTotals.map((r) => ({ date: r.date, value: `${r.value} mL` })))}
          {facts.peri && (
            <>
              <h2 className="heading">{s('peri.changes')}</h2>
              {facts.peri.lastBleed && <p>{s('peri.lastBleed', { date: date(facts.peri.lastBleed) })}</p>}
              {([['peri.gaps', facts.peri.gaps], ['peri.bleed', facts.peri.bleed]] as const).map(([key, rows]) => rows.length > 0 && (
                <p key={key}>{s(key)}: {rows.map((r) => `${date(r.date)}: ${r.value}`).join('; ')}</p>
              ))}
              {facts.peri.symptoms.slice(0, 8).map((x) => (
                <p key={x.id}>{s('peri.month', { name: (SYMPTOMS as readonly string[]).includes(x.id) ? s(`symptom.${x.id as SymptomId}`) : x.id })}: {x.rows.map((r) => `${formatDate(`${r.date}-01`, lang, { month: 'short' })} ${r.value}`).join(', ')}</p>
              ))}
              {facts.peri.sleep !== undefined && <p>{s('peri.sleep', { n: facts.peri.sleep })}</p>}
            </>
          )}
          {values('doc.weight', facts.weights)}
          {values('doc.notes', facts.notes)}
          {values('doc.intimacy', facts.intimacy.map((x) => ({ date: x.date, value: [
            x.value.intimacy && s(`intimacy.${x.value.intimacy}`), x.value.broke && s('sex.broke'), x.value.ec && `${s('ec.taken')} (${s(`ec.${x.value.ec}`)})`,
          ].filter(Boolean).join(', ') })))}
          {facts.contra && facts.contra.uses.length > 0 && (
            <>
              <h2 className="heading">{s('doc.incContra')}</h2>
              <ul>
                {facts.contra.uses.map((u) => (
                  <li key={u.id}>{[s('doc.contraUse', { name: s(`contra.m.${u.method}`), from: date(u.start) }), u.end && s('doc.contraEnd', { to: date(u.end) })].filter(Boolean).join(' ')}</li>
                ))}
              </ul>
              {values('contra.effects', facts.contra.effects.map((x) => ({ date: x.date, value: x.value.map((e) => s(`effect.${e}`)).join(', ') })))}
            </>
          )}
          {facts.flags.length > 0 && (
            <>
              <h2 className="heading">{s('doc.flags')}</h2>
              <ul>{facts.flags.map((f) => <li key={f.id}>{s(`flag.${f.id}`)}</li>)}</ul>
            </>
          )}
          {facts.listed && (
            <>
              <h2 className="heading">{s('doc.list')}</h2>
              <p>{s('doc.exercise', { n: facts.listed.exercise })}</p>
              {facts.listed.medicines.map((m) => (
                <p key={m.name}>{s('doc.medTimes', { name: m.name, n: m.times.length, times: [...new Set(m.times)].sort().slice(0, 8).map((x) => formatTime(x, lang)).join(', ') })}</p>
              ))}
            </>
          )}
          {facts.signs && (
            <>
              <h2 className="heading">{s('signs.title')}</h2>
              <p>{s('signs.condition')}</p>
              <ul>
                {!facts.signs.teen && !facts.signs.facts.hormonal && (
                  <>
                    <li>{s('signs.cycleCount', { n: facts.signs.facts.cycles })}</li>
                    {facts.signs.facts.longest !== undefined && (
                      <>
                        <li>{s('signs.longest', { n: facts.signs.facts.longest })}</li>
                        <li>{s('signs.under21', { n: facts.signs.facts.under21 })}</li>
                        <li>{s('signs.over35', { n: facts.signs.facts.over35 })}</li>
                      </>
                    )}
                  </>
                )}
                {!facts.signs.teen && facts.signs.facts.hormonal && <li>{s('signs.hormonal')}</li>}
                {facts.signs.facts.sinceLast !== undefined && <li>{s('signs.sinceLast', { n: facts.signs.facts.sinceLast })}</li>}
                {facts.signs.levels.map((x) => (
                  <li key={x.sign}>
                    {s('doc.sign', {
                      name: s(`signs.${x.sign}`),
                      latest: s(`signs.level${x.latest}`),
                      highest: s(`signs.level${x.highest}`),
                      month: x.first ? formatDate(x.first, lang, { month: 'long', year: 'numeric' }) : '–',
                    })}
                  </li>
                ))}
                {facts.signs.sleep !== undefined && <li>{s('doc.sleep', { n: facts.signs.sleep })}</li>}
                {facts.signs.movement !== undefined && <li>{s('doc.movement', { n: facts.signs.movement })}</li>}
                {told && facts.signs.told && (
                  <li>{s('doc.told', { answer: s(facts.signs.told === 'skip' ? 'signs.toldSkip' : `action.${facts.signs.told}`) })}</li>
                )}
              </ul>
              {values('doc.weight', facts.signs.weight)}
              {values('doc.waist', facts.signs.waist)}
              <h2 className="heading">{s('doc.questions')}</h2>
              <ul>{list.filter((q) => q.trim()).map((q, i) => <li key={i}>{q}</li>)}</ul>
            </>
          )}
          <CareSummary options={care} lang={lang} onHide={(id) => setCare({ ...care, hidden: [...care.hidden, id] })} />
          <p className="small">{s('doc.footer')}</p>
        </article>
      )}
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['pages', 'extra']}>
      <Doctor />
    </Strings>
  );
}
