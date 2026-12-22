'use client';

import { X } from 'lucide-react';
import { useId, useLayoutEffect, useRef, type ButtonHTMLAttributes, type ReactNode } from 'react';
import { useI18n } from '@/i18n';
import css from './ui.module.css';

export const cx = (...names: (string | false | undefined)[]) => names.filter(Boolean).join(' ');

type Variant = 'outline' | 'primary' | 'plain' | 'warn' | 'icon';

export function buttonClass(variant: Variant = 'outline', wide = false) {
  return cx(css.button, variant !== 'outline' && css[variant], wide && css.wide);
}

export function Button(
  props: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: Variant; wide?: boolean },
) {
  const { variant, wide, className, type = 'button', ...rest } = props;
  return <button type={type} className={cx(buttonClass(variant, wide), className)} {...rest} />;
}

export const Actions = ({ children }: { children: ReactNode }) => (
  <div className={css.actions}>{children}</div>
);

/** Bottom sheet on a native dialog: focus trap, Esc and focus return come with it. */
export function Sheet(props: { title: string; onClose: () => void; children: ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  const { t } = useI18n();
  useLayoutEffect(() => {
    const dialog = ref.current!;
    dialog.showModal();
    return () => dialog.close();
  }, []);
  return (
    <dialog
      ref={ref}
      className={css.sheet}
      aria-labelledby={titleId}
      // Android's Back closes a sheet without always asking first; keep React in step.
      onClose={(e) => !e.currentTarget.open && props.onClose()}
      onCancel={(e) => {
        // A question opened over this sheet answers its own Esc.
        if (e.target !== e.currentTarget) return;
        e.preventDefault();
        props.onClose();
      }}
      onClick={(e) => e.target === e.currentTarget && props.onClose()}
    >
      <div className={css.sheetHead}>
        <h2 id={titleId} className="heading">{props.title}</h2>
        <Button variant="icon" aria-label={t('action.close')} onClick={props.onClose}>
          <X size={22} strokeWidth={1.75} aria-hidden />
        </Button>
      </div>
      <div className={css.sheetBody}>{props.children}</div>
    </dialog>
  );
}

export function Group(props: { label: string; hint?: string; children: ReactNode }) {
  return (
    <fieldset className={css.group}>
      <legend>
        {props.label}
        {props.hint && <span className={css.hint}>{props.hint}</span>}
      </legend>
      <div className={css.chips}>{props.children}</div>
    </fieldset>
  );
}

export function Chip(props: { on: boolean; onClick: () => void; children: ReactNode }) {
  return (
    <button type="button" className={css.chip} aria-pressed={props.on} onClick={props.onClick}>
      {props.children}
    </button>
  );
}

/** One value from a short list. With `clearable`, a second tap removes the choice. */
export function Choice<T extends string | number>(props: {
  label: string;
  hint?: string;
  options: readonly (readonly [T, ReactNode])[];
  value: T | undefined;
  onChange: (value: T | undefined) => void;
  clearable?: boolean;
}) {
  return (
    <Group label={props.label} hint={props.hint}>
      {props.options.map(([value, text]) => (
        <Chip
          key={value}
          on={props.value === value}
          onClick={() => props.onChange(props.clearable && props.value === value ? undefined : value)}
        >
          {text}
        </Chip>
      ))}
    </Group>
  );
}

/** Any number of values from a list. */
export function Multi<T extends string | number>(props: {
  label: string;
  hint?: string;
  options: readonly (readonly [T, ReactNode])[];
  value: readonly T[];
  onChange: (value: T[]) => void;
}) {
  const { value } = props;
  return (
    <Group label={props.label} hint={props.hint}>
      {props.options.map(([option, text]) => (
        <Chip
          key={option}
          on={value.includes(option)}
          onClick={() =>
            props.onChange(value.includes(option) ? value.filter((v) => v !== option) : [...value, option])
          }
        >
          {text}
        </Chip>
      ))}
    </Group>
  );
}

export function Field(
  props: React.InputHTMLAttributes<HTMLInputElement> & { label: string; error?: string },
) {
  const { label, error, ...rest } = props;
  const id = useId();
  return (
    <div className={css.field}>
      <label className={css.label} htmlFor={id}>{label}</label>
      <input
        id={id}
        className={css.input}
        aria-invalid={!!error}
        aria-describedby={error ? `${id}-e` : undefined}
        {...rest}
      />
      {error && <p id={`${id}-e`} className={css.error} role="alert">{error}</p>}
    </div>
  );
}

export function DateField(props: {
  label: string;
  value: string;
  onChange: (value: string) => void;
  min?: string;
  max?: string;
  error?: string;
}) {
  const { onChange, min = '1950-01-01', ...rest } = props;
  return <Field type="date" min={min} onChange={(e) => onChange(e.target.value)} {...rest} />;
}

export function TextArea(props: {
  label: string;
  value: string;
  maxLength: number;
  onChange: (value: string) => void;
}) {
  const id = useId();
  return (
    <div className={css.field}>
      <label className={css.label} htmlFor={id}>{props.label}</label>
      <textarea
        id={id}
        className={css.input}
        value={props.value}
        maxLength={props.maxLength}
        onChange={(e) => props.onChange(e.target.value)}
      />
    </div>
  );
}

export function Select(props: {
  label: string;
  value: string;
  onChange: (value: string) => void;
  options: readonly (readonly [string, string])[];
}) {
  const id = useId();
  return (
    <div className={css.field}>
      <label className={css.label} htmlFor={id}>{props.label}</label>
      <select id={id} className={css.input} value={props.value} onChange={(e) => props.onChange(e.target.value)}>
        {props.options.map(([value, text]) => (
          <option key={value} value={value}>{text}</option>
        ))}
      </select>
    </div>
  );
}

export function Stepper(props: {
  label: string;
  value: number | undefined;
  onChange: (value: number | undefined) => void;
  step: number;
  min: number;
  max: number;
  error?: string;
}) {
  const id = useId();
  const { value, step, min, max } = props;
  const set = (n: number) => props.onChange(Math.min(max, Math.max(min, n)));
  return (
    <div className={css.field}>
      <label className={css.label} htmlFor={id}>{props.label}</label>
      <div className={css.stepper}>
        <Button aria-label={`− ${step}`} onClick={() => set((value ?? min) - step)}>−</Button>
        <input
          id={id}
          className={css.input}
          aria-invalid={!!props.error}
          aria-describedby={props.error ? `${id}-e` : undefined}
          type="number"
          inputMode="numeric"
          value={value ?? ''}
          onChange={(e) =>
            e.target.value === '' ? props.onChange(undefined) : set(Math.round(Number(e.target.value)))
          }
        />
        <Button aria-label={`+ ${step}`} onClick={() => set((value ?? min) + step)}>+</Button>
      </div>
      {props.error && <p id={`${id}-e`} className={css.error} role="alert">{props.error}</p>}
    </div>
  );
}

export function Switch(props: {
  label: string;
  hint?: string;
  checked: boolean;
  onChange: (checked: boolean) => void;
}) {
  return (
    <label className={css.switch}>
      <span>
        {props.label}
        {props.hint && <span className={css.hint}>{props.hint}</span>}
      </span>
      <input
        type="checkbox"
        role="switch"
        checked={props.checked}
        onChange={(e) => props.onChange(e.target.checked)}
      />
    </label>
  );
}

export function Confirm(props: {
  title: string;
  body: string;
  confirm: string;
  danger?: boolean;
  onConfirm: () => void;
  onClose: () => void;
}) {
  const { t } = useI18n();
  return (
    <Sheet title={props.title} onClose={props.onClose}>
      <p>{props.body}</p>
      <Actions>
        <Button onClick={props.onClose}>{t('action.cancel')}</Button>
        <Button variant={props.danger ? 'warn' : 'primary'} onClick={props.onConfirm}>{props.confirm}</Button>
      </Actions>
    </Sheet>
  );
}
