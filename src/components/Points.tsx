'use client';

/* A paragraph of instructions shown one sentence to a line. No word is dropped or changed. */
import { Check, type LucideIcon } from 'lucide-react';
import css from './app.module.css';

export const sentences = (text: string) => text.split(/(?<=[.!?…])\s+/).filter(Boolean);

export function Points({ text, Icon = Check }: { text: string | string[]; Icon?: LucideIcon }) {
  return (
    <ul className={css.points}>
      {[text].flat().flatMap(sentences).map((line) => (
        <li key={line}><Icon size={18} strokeWidth={2} aria-hidden /><span>{line}</span></li>
      ))}
    </ul>
  );
}

export function Steps({ items }: { items: string[] }) {
  return (
    <ol className={css.points}>
      {items.map((line, i) => (
        <li key={line}><span className={css.number} aria-hidden>{i + 1}</span><span>{line}</span></li>
      ))}
    </ol>
  );
}
