'use client';

/*
 * The short list in the log, and the picker behind "All symptoms". Choosing never shows a
 * cause, advice or result, and what she types in the search box is not stored.
 */
import { useState } from 'react';
import { useI18n, type Key } from '@/i18n';
import { LIMITS } from '@/lib/limits';
import { fold, offered, search, shortList, SYMPTOM_GROUPS, type SymGroup } from '@/lib/symptoms';
import type { SymptomId } from '@/lib/types';
import { useApp } from '../AppShell';
import css from '../app.module.css';
import { Button, Field, Multi, Sheet } from '../ui';

export interface SymptomProps {
  value: SymptomId[];
  onChange: (value: SymptomId[]) => void;
  custom: string[];
  setCustom: (value: string[]) => void;
  ownList: string[];
  addOwn: (name: string) => void;
  intimacy: boolean;
}

function Picker(props: SymptomProps & { onClose: () => void }) {
  const { t } = useI18n();
  const [text, setText] = useState('');
  const all = offered(props.intimacy);
  const name = (s: SymptomId) => t(`symptom.${s}`);
  const options = (list: readonly SymptomId[]) => list.map((s) => [s, name(s)] as const);
  // Choosing within one list leaves the others as they are.
  const pick = (list: readonly SymptomId[]) => (chosen: SymptomId[]) =>
    props.onChange([...props.value.filter((s) => !list.includes(s)), ...chosen]);
  const found = fold(text) ? search(text, all, (s) => [name(s), t(`symptom.alias.${s}` as Key)]) : null;
  const own = props.ownList.filter((s) => !found || fold(s).includes(fold(text)));

  return (
    <Sheet title={t('sym.all')} onClose={props.onClose}>
      <Field label={t('sym.search')} type="search" value={text} maxLength={LIMITS.name} onChange={(e) => setText(e.target.value)} />
      {found ? (
        <>
          {!!found.length && <Multi label={t('log.symptoms')} value={props.value.filter((s) => found.includes(s))} onChange={pick(found)} options={options(found)} />}
          {!found.length && !own.length && (
            <>
              <p role="status">{t('sym.none')}</p>
              <Button disabled={props.ownList.length >= 20} onClick={() => { props.addOwn(text.trim()); setText(''); }}>{t('sym.add', { text: text.trim() })}</Button>
            </>
          )}
        </>
      ) : (
        <>
          {!!props.value.length && <Multi label={t('sym.chosen')} value={props.value} onChange={props.onChange} options={options(props.value)} />}
          {(Object.keys(SYMPTOM_GROUPS) as SymGroup[]).map((group) => {
            const list = (SYMPTOM_GROUPS[group] as readonly SymptomId[]).filter((s) => all.includes(s));
            const chosen = props.value.filter((s) => list.includes(s));
            return (
              <details key={group} className={css.details}>
                <summary>{chosen.length ? t('sym.count', { name: t(`symGroup.${group}`), n: chosen.length }) : t(`symGroup.${group}`)}</summary>
                <Multi label={t(`symGroup.${group}`)} value={chosen} onChange={pick(list)} options={options(list)} />
                {group === 'heat' && <p className="small">{t('peri.line.heart')}</p>}
                {group === 'urine' && <p className="small">{t('body.discharge')}</p>}
              </details>
            );
          })}
        </>
      )}
      {!!own.length && <Multi label={t('symGroup.own')} value={props.custom} onChange={props.setCustom} options={own.map((s) => [s, s] as const)} />}
      <Button variant="primary" onClick={props.onClose}>{t('action.done')}</Button>
    </Sheet>
  );
}

export function SymptomField(props: SymptomProps) {
  const { data, profile, today } = useApp();
  const { t } = useI18n();
  const [open, setOpen] = useState(false);
  const [short] = useState(() =>
    shortList(data.logs.filter((l) => l.profileId === profile.id), today, !!profile.peri?.on, props.intimacy));
  const shown = [...new Set([...short, ...props.value])];
  return (
    <>
      <Multi label={t('log.symptoms')} value={props.value} onChange={props.onChange}
        options={shown.map((s) => [s, t(`symptom.${s}`)] as const)} />
      <Button onClick={() => setOpen(true)}>{t('sym.all')}</Button>
      {open && <Picker {...props} onClose={() => setOpen(false)} />}
    </>
  );
}
