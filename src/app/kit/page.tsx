'use client';

import { Minus, Plus, X } from 'lucide-react';
import Link from 'next/link';
import { useState } from 'react';
import { Safety } from '@/components/Safety';
import { useApp } from '@/components/AppShell';
import { Blossom } from '@/components/Blossom';
import css from '@/components/app.module.css';
import { KitProducts, PackMethod, PackDay, PackFields, PackNotices } from '@/components/lazy';
import { medicineDetail } from '@/components/medicineText';
import { Actions, Button, buttonClass, Choice, cx, DateField, Field, Multi, Sheet, Switch } from '@/components/ui';
import { Strings, useI18n } from '@/i18n';
import { estimate, forecast } from '@/lib/cycle/estimate';
import { itemsFor, setDose } from '@/lib/daily';
import { formatDate, formatTime, timeLocal } from '@/lib/dates';
import { newId } from '@/lib/id';
import { formatRupees, isLow, monthTotals, parseRupees } from '@/lib/kit';
import { doseHistory, PURPOSES, SCHEDULES, type Schedule } from '@/lib/medicines';
import type { Op } from '@/lib/store';
import type { KitItem } from '@/lib/types';
import { LIMITS } from '@/lib/limits';

function History({ item, onClose }: { item: KitItem; onClose: () => void }) {
  const { data } = useApp();
  const { t, lang } = useI18n();
  const rows = doseHistory(data, item).slice(0, 90);
  return (
    <Sheet title={`${t('med.history')}: ${item.name}`} onClose={onClose}>
      {!rows.length && <p>{t('med.noHistory')}</p>}
      <ul className={css.list}>
        {rows.map((d) => (
          <li key={`${d.date} ${d.time}`} className={css.row}>
            <span className={css.grow}>{formatDate(d.date, lang)}, {formatTime(d.at ?? d.time, lang)}</span>
            <span>{t(d.skipped ? 'med.skipped' : 'med.taken')}</span>
          </li>
        ))}
      </ul>
    </Sheet>
  );
}

function ItemSheet({ item, kind, onClose }: { item?: KitItem; kind: KitItem['kind']; onClose: () => void }) {
  const { data, profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const change = data.routines.find((r) => r.profileId === profile.id && r.kind === 'change');
  const [name, setName] = useState(item?.name ?? '');
  const [dose, setDoseText] = useState(item?.dose ?? '');
  const [times, setTimes] = useState(item?.times.length ? item.times : ['09:00']);
  const [when, setWhen] = useState<Schedule>(item?.when ?? 'daily');
  const [days, setDays] = useState(item?.days ?? []);
  const [every, setEvery] = useState(item?.every?.toString() ?? '2');
  const [start, setStart] = useState(item?.start ?? '');
  const [end, setEnd] = useState(item?.end ?? '');
  const [food, setFood] = useState(item?.food);
  const [purpose, setPurpose] = useState(item?.for);
  const [forText, setForText] = useState(item?.forText ?? '');
  const [prescriber, setPrescriber] = useState(item?.prescriber ?? '');
  const [history, setHistory] = useState(false);
  const [pack, setPack] = useState<NonNullable<KitItem['pack']>>(item?.pack ?? { type: '21' });
  const [asking, setAsking] = useState<string>();
  const [stock, setStock] = useState(item?.stock?.toString() ?? '');
  const [lowAt, setLowAt] = useState(item?.lowAt?.toString() ?? '');
  const [linked, setLinked] = useState(!!item && change?.supplyId === item.id);
  const medicine = kind === 'medicine';
  const pregnant = profile.stage === 'pregnant';
  const count = (text: string) => {
    const n = Number(text);
    return text.trim() !== '' && Number.isInteger(n) && n >= 0 && n <= 100_000 ? n : undefined;
  };
  const unlink = (id: string): Op[] => {
    if (!change || change.supplyId !== id) return [];
    const next = { ...change };
    delete next.supplyId;
    return [{ put: { kind: 'routines', value: next } }];
  };

  const max = `${Number(today.slice(0, 4)) + 5}-12-31`;
  const valid = !medicine || (
    (when === 'asNeeded' || times.some(Boolean)) &&
    (when !== 'weekdays' || days.length > 0) &&
    (when !== 'interval' || (Number(every) >= 2 && Number(every) <= 90)) &&
    (when !== 'pack' || (!!start && start <= today)) &&
    (!start || start <= max) && (!end || (end <= max && end >= (start || end)))
  );

  const save = () => {
    const value: KitItem = {
      id: item?.id ?? newId(), profileId: profile.id, kind, name: name.trim(),
      times: medicine && when !== 'asNeeded' ? [...new Set(times.filter(Boolean))].sort() : [],
    };
    if (medicine) {
      value.when = when;
      if (dose.trim()) value.dose = dose.trim();
      if (when === 'weekdays') value.days = [...days].sort();
      if (when === 'interval') {
        value.every = Number(every);
        value.start = start || today;
      } else if (start) value.start = start;
      if (when === 'pack') value.pack = pack;
      if (end) value.end = end;
      if (food) value.food = food;
      if (purpose) value.for = purpose;
      if (purpose === 'other' && forText.trim()) value.forText = forText.trim();
      if (prescriber.trim()) value.prescriber = prescriber.trim();
    }
    if (count(stock) !== undefined) value.stock = count(stock);
    if (count(lowAt) !== undefined) value.lowAt = count(lowAt);
    const ops: Op[] = [{ put: { kind: 'items', value } }];
    if (!medicine && change) {
      if (linked) ops.push({ put: { kind: 'routines', value: { ...change, supplyId: value.id } } });
      else ops.push(...unlink(value.id));
    }
    run(ops, t('today.noted'));
    // Asked, never switched on by itself.
    if (value.when === 'pack' && value.for === 'contraception' && !profile.contra?.uses.some((u) => !u.end)) setAsking(value.id);
    else onClose();
  };
  const remove = () => {
    run([{ put: { kind: 'items', value: { ...item!, archived: true } } }, ...unlink(item!.id)], t('daily.removed'));
    onClose();
  };

  return (
    <Sheet title={item ? t('kit.editItem', { name: item.name }) : t(medicine ? 'kit.addMedicine' : 'kit.addSupply')} onClose={onClose}>
      <Field label={t('kit.name')} value={name} maxLength={LIMITS.name} onChange={(e) => setName(e.target.value)} />
      {medicine && (
        <>
          <Field label={t('kit.dose')} value={dose} maxLength={LIMITS.name} onChange={(e) => setDoseText(e.target.value)} />
          <p className={css.muted}>{t('kit.noAdvice')} {t('med.yours')}</p>
          <Choice label={t('med.for')} clearable value={purpose}
            onChange={(p) => {
              setPurpose(p);
              if (p === 'contraception') setWhen('pack');
              else if (when === 'pack') setWhen('daily');
            }}
            options={PURPOSES.filter((x) => x !== 'contraception' || !pregnant || item?.for === x).map((x) => [x, t(`med.for.${x}`)] as const)} />
          {purpose === 'other' && <Field label={t('med.forText')} value={forText} maxLength={LIMITS.name} onChange={(e) => setForText(e.target.value)} />}
          <Field label={t('med.prescriber')} value={prescriber} maxLength={LIMITS.place} onChange={(e) => setPrescriber(e.target.value)} />
          <Choice label={t('med.schedule')} value={when} onChange={(v) => v && setWhen(v)}
            options={SCHEDULES.filter((x) => (x !== 'period' || !pregnant || item?.when === 'period') && (x !== 'pack' || purpose === 'contraception')).map((x) => [x, t(`med.s.${x}`)] as const)} />
          {when === 'weekdays' && (
            <Multi label={t('med.days')} value={days} onChange={setDays}
              options={[0, 1, 2, 3, 4, 5, 6].map((d) => [d, formatDate(`2026-11-0${d + 1}`, lang, { weekday: 'short' })] as const)} />
          )}
          {when === 'interval' && <Field label={t('med.every')} inputMode="numeric" value={every} onChange={(e) => setEvery(e.target.value.replace(/\D/g, ''))} />}
          {when === 'pack' && <PackFields value={pack} onChange={setPack} start={start} onStart={setStart} existing={!!item} />}
          {when !== 'pack' && <DateField label={t('med.start')} value={start} max={max} onChange={setStart} />}
          <DateField label={t('med.end')} value={end} min={start || undefined} max={max} onChange={setEnd} />
          <Choice label={t('med.food')} clearable value={food} onChange={setFood}
            options={(['before', 'after'] as const).map((x) => [x, t(`med.${x}`)] as const)} />
          {when !== 'asNeeded' && (<>
          {times.map((time, i) => (
            <div key={i} className={css.headRow}>
              <div className={css.grow}>
                <Field label={t('kit.time', { n: i + 1 })} type="time" value={time}
                  onChange={(e) => setTimes(times.map((x, j) => (j === i ? e.target.value : x)))} />
              </div>
              {times.length > 1 && (
                <Button variant="icon" aria-label={t('kit.removeTime', { n: i + 1 })} onClick={() => setTimes(times.filter((_, j) => j !== i))}>
                  <X size={22} strokeWidth={1.75} aria-hidden />
                </Button>
              )}
            </div>
          ))}
          {times.length < 12 && <Button onClick={() => setTimes([...times, ''])}>{t('kit.addTime')}</Button>}
          </>)}
          {item && <Button variant="plain" onClick={() => setHistory(true)}>{t('med.history')}</Button>}
          {history && <History item={item!} onClose={() => setHistory(false)} />}
        </>
      )}
      <Field label={t(medicine ? 'kit.stock' : 'kit.count')} inputMode="numeric" value={stock} onChange={(e) => setStock(e.target.value.replace(/\D/g, ''))} />
      {medicine && <Field label={t('med.lowAt')} inputMode="numeric" value={lowAt} onChange={(e) => setLowAt(e.target.value.replace(/\D/g, ''))} />}
      {!medicine && (
        <>
          <Field label={t('kit.lowAt')} inputMode="numeric" value={lowAt} onChange={(e) => setLowAt(e.target.value.replace(/\D/g, ''))} />
          {change && !pregnant && <Switch label={t('kit.linkChange')} checked={linked} onChange={setLinked} />}
        </>
      )}
      {asking && <PackMethod itemId={asking} start={start || today} onClose={onClose} />}
      <Actions>
        {item ? <Button onClick={remove}>{t('action.delete')}</Button> : <Button onClick={onClose}>{t('action.close')}</Button>}
        <Button variant="primary" disabled={!name.trim() || !valid} onClick={save}>{t('action.save')}</Button>
      </Actions>
    </Sheet>
  );
}

function PurchaseSheet({ onClose }: { onClose: () => void }) {
  const { profile, today, run } = useApp();
  const { t } = useI18n();
  const [label, setLabel] = useState('');
  const [amount, setAmount] = useState('');
  const [date, setDate] = useState(today);
  const [error, setError] = useState<string>();
  const save = () => {
    const paise = parseRupees(amount);
    if (paise === null) return setError(t('kit.badAmount'));
    if (!date || date > today) return;
    run([{ put: { kind: 'purchases', value: { id: newId(), profileId: profile.id, date, label: label.trim(), paise } } }], t('today.noted'));
    onClose();
  };
  return (
    <Sheet title={t('kit.addPurchase')} onClose={onClose}>
      <Field label={t('kit.label')} value={label} maxLength={LIMITS.name} onChange={(e) => setLabel(e.target.value)} />
      <Field label={t('kit.amount')} inputMode="decimal" value={amount} error={error} onChange={(e) => setAmount(e.target.value)} />
      <DateField label={t('daily.date')} value={date} max={today} onChange={setDate} />
      <Actions>
        <Button onClick={onClose}>{t('action.close')}</Button>
        <Button variant="primary" disabled={!label.trim() || !amount} onClick={save}>{t('action.save')}</Button>
      </Actions>
    </Sheet>
  );
}

function Kit() {
  const { data, profile, today, run } = useApp();
  const { t, lang } = useI18n();
  const [editing, setEditing] = useState<{ item?: KitItem; kind: KitItem['kind'] } | null>(null);
  const [buying, setBuying] = useState(false);
  const mine = data.items.filter((i) => i.profileId === profile.id && !i.archived);
  const doses = itemsFor(data, profile, today, today).flatMap((r) => (r.type === 'dose' ? [r] : []));
  const periods = data.periods.filter((p) => p.profileId === profile.id);
  const next = profile.stage === 'pregnant' ? undefined : forecast(estimate(periods, profile), today)?.windows[0];
  const purchases = data.purchases.filter((p) => p.profileId === profile.id);
  const totals = monthTotals(purchases, today);
  const most = Math.max(1, ...totals.map((m) => m.paise));
  const thisMonth = purchases.filter((p) => p.date.startsWith(today.slice(0, 7))).sort((a, b) => b.date.localeCompare(a.date));
  const month = (m: string) => formatDate(`${m}-01`, lang, { month: 'short' });
  const stock = (item: KitItem, by: 1 | -1) =>
    run([{ put: { kind: 'items', value: { ...item, stock: Math.max(0, (item.stock ?? 0) + by) } } }], t('today.noted'));
  const row = (item: KitItem) => (
    <button type="button" className={cx(css.rowButton, css.grow)} onClick={() => setEditing({ item, kind: item.kind })}>
      <span className={css.grow}>
        {item.name}
        <span className={css.sub}>
          {[
            item.kind === 'medicine' ? item.dose : '',
            item.kind === 'medicine' ? item.times.map((x) => formatTime(x, lang)).join(', ') : '',
            ...(item.kind === 'medicine' ? medicineDetail(item, t, lang) : []),
            item.stock === undefined ? '' : t('kit.stockLeft', { n: item.stock }),
          ].filter(Boolean).join(', ')}
        </span>
        {item.when === 'pack' && <PackDay item={item} />}
      </span>
    </button>
  );

  return (
    <>
      <h1 className={cx('title', css.statement)}>{t('kit.title')}</h1>
      <div className={css.links}>
        <Link href="/visits/" className={buttonClass()}>{t('nav.visits')}</Link>
        <Link href="/contacts/" className={buttonClass()}>{t('nav.contacts')}</Link>
      </div>
      <div className={css.columns}>
        <div>
          <section className={css.section}>
            <h2 className="heading">{t('kit.doses')}</h2>
            {mine.some((i) => i.when === 'pack') && <PackNotices />}
            {!doses.length && <div className={css.empty}><Blossom size={36} /><p>{t('kit.noDoses')}</p></div>}
            <ul className={css.list}>
              {doses.map((d) => (
                <li key={`${d.medicine.id} ${d.time}`} className={css.row}>
                  <label className={css.check}>
                    <input type="checkbox" checked={d.taken} aria-label={t('daily.mark', { name: d.medicine.name })}
                      onChange={() => run(setDose(data, d.medicine, today, d.time, d.taken ? undefined : timeLocal(), newId), t('today.noted'))} />
                  </label>
                  <span className={css.grow}>
                    {d.medicine.name}
                    <span className={css.sub}>
                      {[
                        formatTime(d.at ?? d.time, lang),
                        d.medicine.food ? t(`med.${d.medicine.food}`) : '',
                        d.skipped ? t('med.skipped') : d.taken ? t('med.taken') : '',
                      ].filter(Boolean).join(', ')}
                    </span>
                  </span>
                  {!d.taken && !d.skipped && (
                    <Button variant="plain" aria-label={t('med.skip', { name: d.medicine.name })}
                      onClick={() => run(setDose(data, d.medicine, today, d.time, timeLocal(), newId, true), t('today.noted'))}>
                      {t('med.skipBtn')}
                    </Button>
                  )}
                </li>
              ))}
            </ul>
            {mine.filter((i) => i.when === 'asNeeded' && (!i.end || i.end >= today)).map((i) => (
              <Button key={i.id} wide onClick={() => { const now = timeLocal(); run(setDose(data, i, today, now, now, newId), t('today.noted')); }}>
                {t('med.tookNow', { name: i.name })}
              </Button>
            ))}
          </section>
          <section className={css.section}>
            <h2 className="heading">{t('kit.medicines')}</h2>
            <ul className={css.list}>
              {mine.filter((i) => i.kind === 'medicine').map((i) => <li key={i.id} className={css.row}>{row(i)}</li>)}
            </ul>
            <Button onClick={() => setEditing({ kind: 'medicine' })}>{t('kit.addMedicine')}</Button>
            <p className={css.muted}>{t('rem.cannot')}</p>
          </section>
        </div>
        <div>
          <section className={css.section}>
            <h2 className="heading">{t('kit.supplies')}</h2>
            {profile.stage !== 'pregnant' && <KitProducts />}
            <ul className={css.list}>
              {mine.filter((i) => i.kind === 'supply').map((i) => (
                <li key={i.id} className={css.row}>
                  {row(i)}
                  <Button variant="icon" aria-label={t('kit.less', { name: i.name })} disabled={!i.stock} onClick={() => stock(i, -1)}>
                    <Minus size={22} strokeWidth={1.75} aria-hidden />
                  </Button>
                  <Button variant="icon" aria-label={t('kit.more', { name: i.name })} onClick={() => stock(i, 1)}>
                    <Plus size={22} strokeWidth={1.75} aria-hidden />
                  </Button>
                </li>
              ))}
            </ul>
            {mine.filter(isLow).map((i) => (
              <p key={i.id} className={cx(css.panel, css.warnPanel)}>
                {i.name}. {i.kind === 'supply' && next && next.from > today ? t('kit.lowBefore', { date: formatDate(next.from, lang) }) : t('kit.low')}
              </p>
            ))}
            {next && next.from > today && mine.some(isLow) && <Safety />}
            <Button onClick={() => setEditing({ kind: 'supply' })}>{t('kit.addSupply')}</Button>
          </section>
          <section className={css.section}>
            <h2 className="heading">{t('kit.spent')}</h2>
            <p className="title">{formatRupees(totals[totals.length - 1].paise)}</p>
            {purchases.length > 0 && (
              <svg className={css.bars} viewBox="0 0 300 120" role="img"
                aria-label={`${t('kit.chart')}. ${totals.map((m) => `${month(m.month)} ${formatRupees(m.paise)}`).join(', ')}`}>
                {totals.map((m, i) => (
                  <g key={m.month}>
                    <rect x={i * 50 + 10} y={100 - (m.paise / most) * 90} width={30} height={(m.paise / most) * 90} rx={6} />
                    <text x={i * 50 + 25} y={116} textAnchor="middle">{month(m.month)}</text>
                  </g>
                ))}
              </svg>
            )}
            <Button onClick={() => setBuying(true)}>{t('kit.addPurchase')}</Button>
            {!!thisMonth.length && (
              <>
                <h3 className="heading">{t('kit.recent')}</h3>
                <ul className={css.list}>
                  {thisMonth.map((p) => (
                    <li key={p.id} className={css.row}>
                      <span className={css.grow}>
                        {p.label}
                        <span className={css.sub}>{formatDate(p.date, lang)}, {formatRupees(p.paise)}</span>
                      </span>
                      <Button variant="icon" aria-label={t('kit.deletePurchase', { name: p.label })}
                        onClick={() => run([{ remove: { kind: 'purchases', id: p.id } }], t('daily.removed'))}>
                        <X size={22} strokeWidth={1.75} aria-hidden />
                      </Button>
                    </li>
                  ))}
                </ul>
              </>
            )}
          </section>
        </div>
      </div>
      {editing && <ItemSheet {...editing} onClose={() => setEditing(null)} />}
      {buying && <PurchaseSheet onClose={() => setBuying(false)} />}
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['extra', 'care']}>
      <Kit />
    </Strings>
  );
}
