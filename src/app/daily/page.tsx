'use client';

import { TopBar } from '@/components/TopBar';
import { ArrowDown, ArrowUp } from 'lucide-react';
import { useState } from 'react';
import { useApp } from '@/components/AppShell';
import { Blossom } from '@/components/Blossom';
import css from '@/components/app.module.css';
import { PresetSheet } from '@/components/lazy';
import { Actions, Button, Chip, Choice, cx, Field, Multi, Select, Sheet, Switch } from '@/components/ui';
import { useItemName } from '@/components/useItemName';
import { useI18n, Strings } from '@/i18n';
import { activeItems, MAX_CUSTOM_ITEMS, usualTime } from '@/lib/daily';
import { addDays, formatDate, formatTime } from '@/lib/dates';
import { newId } from '@/lib/id';
import type { Op } from '@/lib/store';
import type { RoutineItem } from '@/lib/types';
import { LIMITS } from '@/lib/limits';

function History() {
  const { data, profile, today } = useApp();
  const { t, lang } = useI18n();
  const name = useItemName();
  const [days, setDays] = useState(7);
  const items = data.routines.filter((r) => r.profileId === profile.id).sort((a, b) => a.order - b.order);
  const medicines = data.items.filter((m) => m.profileId === profile.id && m.kind === 'medicine');
  const [chosen, setChosen] = useState('');
  const id = chosen || items[0]?.id || '';
  const from = addDays(today, 1 - days);

  const entries = [
    ...data.ticks.filter((x) => x.itemId === id).map((x) => ({ date: x.date, time: x.time })),
    ...data.logs
      .filter((l) => l.profileId === profile.id)
      .flatMap((l) => l.doses.filter((d) => d.itemId === id && !d.skipped).map((d) => ({ date: l.date, time: d.at ?? d.time }))),
  ]
    .filter((e) => e.date >= from && e.date <= today)
    .sort((a, b) => b.date.localeCompare(a.date) || a.time.localeCompare(b.time));
  const dates = [...new Set(entries.map((e) => e.date))];
  const usual = usualTime(entries.map((e) => e.time));
  const hour = (h: number) => formatTime(`${String(h % 24).padStart(2, '0')}:00`, lang);

  return (
    <div className={css.section}>
      <Select
        label={t('daily.item')}
        value={id}
        onChange={setChosen}
        options={[
          ...items.map((i) => [i.id, name(i)] as const),
          ...medicines.map((m) => [m.id, m.name] as const),
        ]}
      />
      <Choice label={t('daily.days')} value={days} onChange={(v) => v && setDays(v)}
        options={[[7, t('daily.last7')], [30, t('daily.last30')]]} />
      {usual && <p>{t('daily.usual', { from: hour(usual.from), to: hour(usual.to) })}</p>}
      {!dates.length && <div className={css.empty}><Blossom size={36} /><p>{t('daily.historyEmpty')}</p></div>}
      <ul className={css.list}>
        {dates.map((date) => (
          <li key={date} className={css.row}>
            <span className={css.grow}>
              {formatDate(date, lang, { weekday: 'short', day: 'numeric', month: 'long' })}
              <span className={css.sub}>
                {entries.filter((e) => e.date === date).map((e) => formatTime(e.time, lang)).join(', ')}
              </span>
            </span>
          </li>
        ))}
      </ul>
    </div>
  );
}

type Show = 'daily' | 'period' | 'weekdays';

function ItemSheet({ item, onClose }: { item?: RoutineItem; onClose: () => void }) {
  const { data, profile, run } = useApp();
  const { t, lang } = useI18n();
  const name = useItemName();
  const [title, setTitle] = useState(item ? name(item) : '');
  const [show, setShow] = useState<Show>(!item ? 'daily' : Array.isArray(item.show) ? 'weekdays' : item.show);
  const [weekdays, setWeekdays] = useState<number[]>(Array.isArray(item?.show) ? item.show : []);
  const [repeat, setRepeat] = useState(item?.repeat ?? false);
  const pregnant = profile.stage === 'pregnant';

  const save = () => {
    const base: RoutineItem = item ?? {
      id: newId(), profileId: profile.id, kind: 'custom', repeat, show: 'daily',
      order: Math.max(0, ...activeItems(data, profile.id).map((i) => i.order)) + 1,
    };
    const value: RoutineItem = { ...base, repeat, show: show === 'weekdays' ? [...weekdays].sort() : show };
    // A built-in keeps following the language until she renames it.
    if (title.trim() !== t(`daily.${base.kind}`) || base.kind === 'custom') value.name = title.trim();
    else delete value.name;
    run([{ put: { kind: 'routines', value } }], t('today.noted'));
    onClose();
  };

  return (
    <Sheet title={item ? name(item) : t('daily.newItem')} onClose={onClose}>
      <Field label={t('daily.name')} value={title} maxLength={LIMITS.name} onChange={(e) => setTitle(e.target.value)} />
      <Choice
        label={t('daily.showOn')}
        value={show}
        onChange={(v) => v && setShow(v)}
        options={[
          ['daily', t('daily.everyDay')],
          ...(pregnant ? [] : [['period', t('daily.periodDays')] as const]),
          ['weekdays', t('daily.weekdays')],
        ]}
      />
      {show === 'weekdays' && (
        <Multi label={t('daily.weekdays')} value={weekdays} onChange={setWeekdays}
          // 2023-01-01 was a Sunday.
          options={[0, 1, 2, 3, 4, 5, 6].map((d) => [d, formatDate(addDays('2023-01-01', d), lang, { weekday: 'short' })] as const)} />
      )}
      <Switch label={t('daily.repeat')} checked={repeat} onChange={setRepeat} />
      <Actions>
        {item ? (
          <Button onClick={() => { run([{ put: { kind: 'routines', value: { ...item, archived: true } } }], t('daily.removed')); onClose(); }}>
            {t('daily.remove')}
          </Button>
        ) : (
          <Button onClick={onClose}>{t('action.close')}</Button>
        )}
        <Button variant="primary" disabled={!title.trim() || (show === 'weekdays' && !weekdays.length)} onClick={save}>
          {t('action.save')}
        </Button>
      </Actions>
    </Sheet>
  );
}

function EditList() {
  const { data, profile, run } = useApp();
  const { t } = useI18n();
  const name = useItemName();
  const [editing, setEditing] = useState<RoutineItem | 'new' | null>(null);
  const [preset, setPreset] = useState(false);
  const pregnant = profile.stage === 'pregnant';
  const items = activeItems(data, profile.id).filter((i) => !(pregnant && i.kind === 'change'));
  const removed = data.routines.filter((r) => r.profileId === profile.id && r.archived);
  const custom = items.filter((i) => i.kind === 'custom').length;

  const swap = (index: number, by: -1 | 1) => {
    const next = [...items];
    [next[index], next[index + by]] = [next[index + by], next[index]];
    const ops: Op[] = next.flatMap((value, order): Op[] =>
      value.order === order ? [] : [{ put: { kind: 'routines', value: { ...value, order } } }]);
    run(ops, t('today.noted'));
  };

  const showLabel = (i: RoutineItem) =>
    t(Array.isArray(i.show) ? 'daily.weekdays' : i.show === 'period' ? 'daily.periodDays' : 'daily.everyDay');

  return (
    <div className={css.section}>
      <ul className={css.list}>
        {items.map((item, index) => (
          <li key={item.id} className={css.row}>
            <button type="button" className={cx(css.rowButton, css.grow)} onClick={() => setEditing(item)}>
              <span className={css.grow}>
                {name(item)}
                <span className={css.sub}>{showLabel(item)}</span>
              </span>
            </button>
            <Button variant="icon" disabled={index === 0} aria-label={t('daily.up', { name: name(item) })} onClick={() => swap(index, -1)}>
              <ArrowUp size={22} strokeWidth={1.75} aria-hidden />
            </Button>
            <Button variant="icon" disabled={index === items.length - 1} aria-label={t('daily.down', { name: name(item) })} onClick={() => swap(index, 1)}>
              <ArrowDown size={22} strokeWidth={1.75} aria-hidden />
            </Button>
          </li>
        ))}
      </ul>
      {custom >= MAX_CUSTOM_ITEMS ? (
        <p className={css.muted}>{t('daily.itemLimit')}</p>
      ) : (
        <Button wide onClick={() => setEditing('new')}>{t('daily.newItem')}</Button>
      )}
      {!pregnant && <Button wide onClick={() => setPreset(true)}>{t('daily.preset')}</Button>}
      {!!removed.length && (
        <>
          <h2 className="heading">{t('daily.removedHeading')}</h2>
          <div className={css.stack}>
            {removed.map((item) => (
              <Button key={item.id} onClick={() => run([{ put: { kind: 'routines', value: { ...item, archived: false } } }], t('today.noted'))}>
                {t('daily.restore', { name: name(item) })}
              </Button>
            ))}
          </div>
        </>
      )}
      {editing && <ItemSheet item={editing === 'new' ? undefined : editing} onClose={() => setEditing(null)} />}
      {preset && <PresetSheet onClose={() => setPreset(false)} />}
    </div>
  );
}

function Daily() {
  const { t } = useI18n();
  // Rendered only on the client, after the store has loaded.
  const [view, setView] = useState(() =>
    new URLSearchParams(window.location.search).get('view') === 'edit' ? 'edit' : 'history');
  return (
    <>
      <TopBar title={t('daily.page')} />
      <Actions>
        <Chip on={view === 'history'} onClick={() => setView('history')}>{t('daily.history')}</Chip>
        <Chip on={view === 'edit'} onClick={() => setView('edit')}>{t('daily.editList')}</Chip>
      </Actions>
      {view === 'edit' ? <EditList /> : <History />}
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['pages']}>
      <Daily />
    </Strings>
  );
}
