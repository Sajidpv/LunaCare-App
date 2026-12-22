'use client';

import { useApp } from '@/components/AppShell';
import css from '@/components/app.module.css';
import { Guide } from '@/components/Guide';
import { cx, Switch } from '@/components/ui';
import { Strings, useI18n, type Key } from '@/i18n';
import { toDay } from '@/lib/dates';
import { getStore } from '@/lib/useStore';

const PARTS: { title: Key; veg: Key; also: Key }[] = [
  { title: 'food.vegetables', veg: 'food.vegetablesVeg', also: 'food.same' },
  { title: 'food.protein', veg: 'food.proteinVeg', also: 'food.proteinAlso' },
  { title: 'food.grain', veg: 'food.grainVeg', also: 'food.same' },
  { title: 'food.fruit', veg: 'food.fruitVeg', also: 'food.same' },
];
const MEALS: { title: Key; options: Key[] }[] = [
  { title: 'food.breakfast', options: ['food.b1', 'food.b2', 'food.b3'] },
  { title: 'food.lunch', options: ['food.l1', 'food.l2'] },
  { title: 'food.evening', options: ['food.e1', 'food.e2', 'food.e3', 'food.e4'] },
  { title: 'food.dinner', options: ['food.d1', 'food.d2', 'food.d3'] },
];

/** Half vegetables, a quarter protein, a quarter grain. Labels are in the list beside it. */
function Plate() {
  const { t } = useI18n();
  return (
    <figure className={css.plateFigure}>
      <svg className={css.plate} viewBox="0 0 200 200" role="img" aria-label={t('food.plate')}>
        <path d="M100 8A92 92 0 0 0 100 192Z" />
        <path d="M100 8A92 92 0 0 1 192 100H100Z" />
        <path d="M100 100H192A92 92 0 0 1 100 192Z" />
        <text x="54" y="105">1</text>
        <text x="138" y="66">2</text>
        <text x="138" y="145">3</text>
      </svg>
      <figcaption>
        <ol>
          <li>{t('food.vegetables')}</li>
          <li>{t('food.protein')}</li>
          <li>{t('food.grain')}</li>
        </ol>
      </figcaption>
    </figure>
  );
}

function Adult() {
  const { profile, today } = useApp();
  const { t } = useI18n();
  const signs = profile.bodySigns!;
  // The order rotates by week, never by anything she has logged.
  const week = Math.floor((toDay(today) + 3) / 7);
  const hide = (hideFood: boolean) =>
    void getStore().commit([{ put: { kind: 'profiles', value: { ...profile, bodySigns: { ...signs, hideFood } } } }]);

  return (
    <>
      <p className={cx(css.panel, css.warnPanel)}>{t('food.intro')}</p>
      <Switch label={t('food.hide')} checked={signs.hideFood} onChange={hide} />
      {signs.hideFood ? (
        <p className={css.muted}>{t('food.hidden')}</p>
      ) : (
        <>
          <p>{t('signs.noBest')}</p>
          <section className={css.section}>
            <h2 className="heading">{t('food.plateTitle')}</h2>
            <Plate />
            <p>{t('food.plate')}</p>
            <p>{t('food.portions')}</p>
          </section>
          <section className={css.section}>
            {PARTS.map((part) => (
              <div key={part.title}>
                <h3 className="heading">{t(part.title)}</h3>
                <table className={css.table}>
                  <tbody>
                    <tr><th scope="row">{t('food.colVeg')}</th><td>{t(part.veg)}</td></tr>
                    <tr><th scope="row">{t('food.colAlso')}</th><td>{t(part.also)}</td></tr>
                  </tbody>
                </table>
              </div>
            ))}
          </section>
          <section className={css.section}>
            <h2 className="heading">{t('food.ideas')}</h2>
            {MEALS.map(({ title, options }) => (
              <div key={title}>
                <h3 className="heading">{t(title)}</h3>
                <ul>
                  {options.map((_, i) => options[(week + i) % options.length]).map((key) => <li key={key}>{t(key)}</li>)}
                </ul>
              </div>
            ))}
          </section>
          <section className={css.section}>
            <h2 className="heading">{t('food.habits')}</h2>
            <ul>
              {([1, 2, 3, 4, 5] as const).map((n) => <li key={n}>{t(`food.h${n}`)}</li>)}
            </ul>
            <p>{t('food.festival')}</p>
          </section>
        </>
      )}
    </>
  );
}

function Teen() {
  const { t } = useI18n();
  return (
    <>
      <p className={css.panel}>{t('food.teen')}</p>
      <p>{t('food.teenMore')}</p>
    </>
  );
}

export default function Page() {
  return (
    <Strings need={['pages', 'extra']}>
      <Guide title="food.title">{(mode) => (mode === 'adult' ? <Adult /> : <Teen />)}</Guide>
    </Strings>
  );
}
