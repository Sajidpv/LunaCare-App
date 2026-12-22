'use client';

import { CircleAlert, Info } from 'lucide-react';
import { useSyncExternalStore } from 'react';
import { useI18n } from '@/i18n';
import { installPrompt, isInApp, isIos, isStandalone } from '@/lib/device';
import css from './app.module.css';
import { Points } from './Points';
import { Button, cx } from './ui';

const where = () => (isStandalone() ? 'installed' : isInApp() ? 'inApp' : isIos() ? 'ios' : 'other');

/* Line drawings of what to tap. */
const Icon = ({ d }: { d: string }) => (
  <svg viewBox="0 0 48 48" aria-hidden><path d={d} /></svg>
);
const SHARE = 'M16 18H12V42H36V18H32M24 6V30M16 14L24 6L32 14';
const ADD = 'M9 9H39V39H9ZM24 16V32M16 24H32';
const MENU = 'M24 10v1M24 24v1M24 37v1';

export function InstallHelp() {
  const { t } = useI18n();
  const place = useSyncExternalStore(() => () => {}, where, () => 'other' as const);
  const prompt = useSyncExternalStore(installPrompt.subscribe, installPrompt.get, () => null);
  const steps = (title: string, list: [string, string][]) => (
    <>
      <h3 className="heading">{title}</h3>
      <ol className={css.moves}>
        {list.map(([d, text]) => (
          <li key={text}><Icon d={d} /><p>{text}</p></li>
        ))}
      </ol>
    </>
  );
  const ios = steps(t('install.ios'), [[SHARE, t('install.ios1')], [ADD, t('install.ios2')]]);
  const android = steps(t('install.android'), [[MENU, t('install.android1')], [ADD, t('install.android2')]]);

  // What can lose data comes first; the steps for the other kind of phone are folded away.
  return (
    <>
      {place === 'installed' ? (
        <p>{t('install.installed')}</p>
      ) : place === 'inApp' ? (
        <p className={cx(css.panel, css.warnPanel)}>{t('install.inApp')}</p>
      ) : (
        <>
          <div className={cx(css.panel, css.warnPanel)}><Points Icon={CircleAlert} text={t('install.iosData')} /></div>
          {prompt && <Button variant="primary" onClick={() => void installPrompt.show()}>{t('install.button')}</Button>}
          {place === 'ios' ? ios : (
            <>
              {android}
              <details className={css.details}><summary>{t('install.other')}</summary>{ios}</details>
            </>
          )}
        </>
      )}
      <Points Icon={Info} text={t('install.storage')} />
    </>
  );
}
